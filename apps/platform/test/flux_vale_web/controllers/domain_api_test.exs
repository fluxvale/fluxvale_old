defmodule FluxValeWeb.Controllers.DomainApiTest do
  use FluxValeWeb.ConnCase, async: true
  use Mimic

  import Ecto.Query

  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Certificate
  alias FluxVale.Clients.K8s.Resources.Ingress
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Domain
  alias FluxVale.Infrastructure.Pod
  alias Kubereq.Kubeconfig

  setup_all do
    Mimic.copy(Client)
    Mimic.copy(Certificate)
    Mimic.copy(Ingress)
    :ok
  end

  setup %{conn: conn} do
    stub(Client, :kubeconfig, fn ->
      {:error, %Error{reason: :connection_error, message: "K8s client not running"}}
    end)

    user = build_user(%{email: "domainowner@example.com"})
    other_user = build_user(%{email: "other@example.com"})

    cluster =
      Cluster.create!(
        %{
          name: "Test Cluster",
          slug: "test-cluster",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1"
        },
        actor: user
      )

    pod =
      Pod.create!(
        %{
          name: "Domain Test Pod",
          cluster_id: cluster.id,
          image: "nginx:alpine",
          port: 80
        },
        actor: user
      )

    conn = Phoenix.ConnTest.init_test_session(conn, %{})

    {:ok, conn: conn, user: user, other_user: other_user, cluster: cluster, pod: pod}
  end

  defp authenticate(conn, user) do
    Plug.Conn.put_session(conn, :user_id, user.id)
  end

  defp create_domain_attrs(pod, attrs \\ %{}) do
    %{
      "data" => %{
        "type" => "domain",
        "attributes" =>
          Map.merge(
            %{
              "name" => "myapp.example.com",
              "pod_id" => pod.id
            },
            attrs
          )
      }
    }
  end

  defp set_domain_verified(domain, cert_secret_name) do
    domain
    |> Ash.Changeset.for_update(
      :update_status,
      %{
        status: :verified,
        certificate_secret_name: cert_secret_name,
        status_message: nil
      },
      authorize?: false
    )
    |> Ash.update!()
  end

  defp set_pod_namespace(pod, namespace) do
    query = from(p in Pod, where: p.id == ^pod.id)
    FluxVale.Repo.update_all(query, set: [namespace: namespace, status: :running])
    {:ok, Pod.get_by_id!(pod.id, authorize?: false)}
  end

  describe "GET /api/json/domains (list)" do
    test "returns empty list for unauthenticated requests", %{conn: conn} do
      conn = get(conn, "/api/json/domains")

      assert response(conn, 200)
      body = json_response(conn, 200)
      assert body["data"] == []
    end

    test "returns only the authenticated user's domains", %{
      conn: conn,
      user: user,
      other_user: other_user,
      pod: pod
    } do
      user_domain =
        Domain.create!(%{name: "user.example.com", pod_id: pod.id}, actor: user)

      other_pod =
        Pod.create!(
          %{
            name: "Other Pod",
            cluster_id: pod.cluster_id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      other_domain =
        Domain.create!(%{name: "other.example.com", pod_id: other_pod.id}, actor: other_user)

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/domains")

      assert response(conn, 200)
      body = json_response(conn, 200)

      domain_ids = Enum.map(body["data"], & &1["id"])
      assert user_domain.id in domain_ids
      refute other_domain.id in domain_ids
    end
  end

  describe "GET /api/json/domains/:id (get)" do
    test "returns domain details for owner", %{conn: conn, user: user, pod: pod} do
      domain =
        Domain.create!(%{name: "get.example.com", pod_id: pod.id}, actor: user)

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/domains/#{domain.id}")

      body = json_response(conn, 200)
      assert body["data"]["id"] == domain.id
      assert body["data"]["type"] == "domain"
      assert body["data"]["attributes"]["name"] == "get.example.com"
      assert body["data"]["attributes"]["status"] == "pending"
    end

    test "returns 404 for non-owner", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      other_pod =
        Pod.create!(
          %{
            name: "Other Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      domain =
        Domain.create!(%{name: "private.example.com", pod_id: other_pod.id}, actor: other_user)

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/domains/#{domain.id}")

      assert response(conn, 404)
    end
  end

  describe "POST /api/json/domains (create)" do
    test "creates a domain with user_id from session", %{conn: conn, user: user, pod: pod} do
      attrs = create_domain_attrs(pod)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/domains", attrs)

      body = json_response(conn, 201)
      assert body["data"]["attributes"]["name"] == "myapp.example.com"
      assert body["data"]["attributes"]["status"] == "pending"

      domain_id = body["data"]["id"]
      domain = Domain.get_by_id!(domain_id, actor: user)
      assert domain.user_id == user.id
      assert domain.pod_id == pod.id
    end

    test "returns 400 for unauthenticated requests", %{conn: conn, pod: pod} do
      attrs = create_domain_attrs(pod)

      conn =
        conn
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/domains", attrs)

      assert response(conn, 400)
    end

    test "returns 400 for missing required fields", %{conn: conn, user: user} do
      attrs = %{
        "data" => %{
          "type" => "domain",
          "attributes" => %{
            "name" => "missing-pod-id.example.com"
          }
        }
      }

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/domains", Jason.encode!(attrs))

      assert response(conn, 400)
    end

    test "returns 400 for invalid domain name", %{conn: conn, user: user, pod: pod} do
      attrs = create_domain_attrs(pod, %{"name" => "INVALID Domain!!!"})

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/domains", Jason.encode!(attrs))

      assert response(conn, 400)
    end

    test "rejects creating a domain on another user's pod", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      other_pod =
        Pod.create!(
          %{
            name: "Victim Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      attrs = create_domain_attrs(other_pod, %{"name" => "hijack.example.com"})

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/domains", Jason.encode!(attrs))

      assert response(conn, 400)
    end

    test "enforces 1-domain-per-pod MVP limit", %{conn: conn, user: user, pod: pod} do
      Domain.create!(%{name: "first.example.com", pod_id: pod.id}, actor: user)

      attrs = create_domain_attrs(pod, %{"name" => "second.example.com"})

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/domains", Jason.encode!(attrs))

      assert response(conn, 400)
    end
  end

  describe "DELETE /api/json/domains/:id (destroy)" do
    test "destroys a pending domain for owner (no K8s cleanup needed)", %{
      conn: conn,
      user: user,
      pod: pod
    } do
      domain =
        Domain.create!(%{name: "delete.example.com", pod_id: pod.id}, actor: user)

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/domains/#{domain.id}")

      assert response(conn, 200)
      assert {:error, _error} = Domain.get_by_id(domain.id, actor: user)
    end

    test "returns 404 for non-owner", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      other_pod =
        Pod.create!(
          %{
            name: "Other Delete Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      domain =
        Domain.create!(%{name: "notyours.example.com", pod_id: other_pod.id}, actor: other_user)

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/domains/#{domain.id}")

      assert response(conn, 404)
    end

    test "destroys a verified domain and cleans up K8s resources", %{
      conn: conn,
      user: user,
      pod: pod
    } do
      stub(Client, :kubeconfig, fn -> {:ok, %Kubeconfig{}} end)

      domain =
        %{name: "verified.example.com", pod_id: pod.id}
        |> Domain.create!(actor: user)
        |> set_domain_verified("verified-example-com-tls")

      {:ok, _running_pod} = set_pod_namespace(pod, "app-test-ns")

      expect(Ingress, :delete, fn _kubeconfig, "app-test-ns", "app-ingress-verified-example-com" ->
        :ok
      end)

      expect(Certificate, :delete, fn _kubeconfig, "app-test-ns", "verified-example-com" ->
        :ok
      end)

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/domains/#{domain.id}")

      assert response(conn, 200)
      assert {:error, _error} = Domain.get_by_id(domain.id, actor: user)
    end

    test "destroys a verified domain when K8s resources are already gone (not_found)", %{
      conn: conn,
      user: user,
      pod: pod
    } do
      stub(Client, :kubeconfig, fn -> {:ok, %Kubeconfig{}} end)

      domain =
        %{name: "gone.example.com", pod_id: pod.id}
        |> Domain.create!(actor: user)
        |> set_domain_verified("gone-example-com-tls")

      {:ok, _running_pod} = set_pod_namespace(pod, "app-gone-ns")

      expect(Ingress, :delete, fn _kubeconfig, "app-gone-ns", "app-ingress-gone-example-com" ->
        {:error, %Error{reason: :not_found, message: "not found"}}
      end)

      expect(Certificate, :delete, fn _kubeconfig, "app-gone-ns", "gone-example-com" ->
        {:error, %Error{reason: :not_found, message: "not found"}}
      end)

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/domains/#{domain.id}")

      assert response(conn, 200)
      assert {:error, _error} = Domain.get_by_id(domain.id, actor: user)
    end

    test "returns 400 when K8s cleanup fails with a non-not-found error", %{
      conn: conn,
      user: user,
      pod: pod
    } do
      stub(Client, :kubeconfig, fn -> {:ok, %Kubeconfig{}} end)

      domain =
        %{name: "fail.example.com", pod_id: pod.id}
        |> Domain.create!(actor: user)
        |> set_domain_verified("fail-example-com-tls")

      {:ok, _running_pod} = set_pod_namespace(pod, "app-fail-ns")

      expect(Ingress, :delete, fn _kubeconfig, "app-fail-ns", "app-ingress-fail-example-com" ->
        {:error, %Error{reason: :connection_error, message: "K8s API unreachable"}}
      end)

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/domains/#{domain.id}")

      assert response(conn, 400)
    end

    test "destroys a verified domain when pod has no namespace (skip K8s cleanup)", %{
      conn: conn,
      user: user,
      pod: pod
    } do
      domain =
        %{name: "nsless.example.com", pod_id: pod.id}
        |> Domain.create!(actor: user)
        |> set_domain_verified("nsless-example-com-tls")

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/domains/#{domain.id}")

      assert response(conn, 200)
      assert {:error, _error} = Domain.get_by_id(domain.id, actor: user)
    end
  end

  describe "PATCH /api/json/domains/:id/verify" do
    test "returns 200 for owner (domain goes to error without K8s)", %{
      conn: conn,
      user: user,
      pod: pod
    } do
      domain =
        Domain.create!(%{name: "verify.example.com", pod_id: pod.id}, actor: user)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/domains/#{domain.id}/verify", %{
          "data" => %{"type" => "domain", "id" => domain.id}
        })

      assert response(conn, 200)
      body = json_response(conn, 200)
      assert body["data"]["attributes"]["status"] == "error"
    end

    test "returns 404 for non-owner", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      other_pod =
        Pod.create!(
          %{
            name: "Other Verify Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      domain =
        Domain.create!(%{name: "noverify.example.com", pod_id: other_pod.id}, actor: other_user)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/domains/#{domain.id}/verify", %{
          "data" => %{"type" => "domain", "id" => domain.id}
        })

      assert response(conn, 404)
    end
  end
end
