defmodule FluxVale.Infrastructure.DomainTest do
  use FluxVale.DataCase, async: true
  use Mimic

  alias Ash.Error.Invalid
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Domain
  alias FluxVale.Infrastructure.Pod

  setup_all do
    Mimic.copy(Client)
    :ok
  end

  setup do
    stub(Client, :kubeconfig, fn ->
      {:error, Error.connection_error("K8s client not running")}
    end)

    user = Ash.Seed.seed!(User, %{email: "domain-test@example.com"})

    cluster =
      Cluster.create!(
        %{
          name: "Domain Test Cluster",
          slug: "domain-test-cluster",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1:12345"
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

    {:ok, user: user, cluster: cluster, pod: pod}
  end

  describe "create" do
    test "creates a domain with valid attributes", %{pod: pod, user: user} do
      domain =
        Domain.create!(
          %{
            name: "myapp.example.com",
            pod_id: pod.id
          },
          actor: user
        )

      assert domain.name == "myapp.example.com"
      assert domain.status == :pending
      assert domain.pod_id == pod.id
      assert domain.user_id == user.id
      assert is_nil(domain.certificate_secret_name)
      assert domain.id
      assert domain.inserted_at
    end

    test "defaults status to :pending", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "a.example.com", pod_id: pod.id}, actor: user)

      assert domain.status == :pending
    end

    test "validates name format", %{pod: pod, user: user} do
      assert_raise Invalid, ~r/must be a valid domain/, fn ->
        Domain.create!(%{name: "Has Spaces!", pod_id: pod.id}, actor: user)
      end
    end

    test "rejects names longer than 253 characters (RFC 1035)", %{pod: pod, user: user} do
      too_long = String.duplicate("a", 254)

      assert_raise Invalid, ~r/must be 253 characters or fewer/, fn ->
        Domain.create!(%{name: too_long, pod_id: pod.id}, actor: user)
      end
    end

    test "validates status enum values", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "enum.example.com", pod_id: pod.id}, actor: user)

      assert_raise Invalid, ~r/is invalid/, fn ->
        Domain.update!(domain, %{status: :bogus}, actor: user)
      end
    end

    test "requires pod_id" do
      assert_raise Invalid, ~r/is required/, fn ->
        Domain.create!(%{name: "no-pod.example.com"},
          actor: Ash.Seed.seed!(User, %{email: "x@x.io"})
        )
      end
    end

    test "requires user_id when no actor is present (SetUserFromActor is a no-op)", %{
      pod: pod
    } do
      # With no actor, SetUserFromActor leaves user_id unset and the presence
      # validation rejects the record. authorize?: false bypasses the create
      # policy (actor_present) so this change/validations path is exercised.
      assert {:error, %Invalid{}} =
               Domain.create(%{name: "no-actor.example.com", pod_id: pod.id}, authorize?: false)
    end
  end

  describe "identities" do
    test "enforces one domain per pod (MVP limit)", %{pod: pod, user: user} do
      Domain.create!(%{name: "first.example.com", pod_id: pod.id}, actor: user)

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Domain.create!(%{name: "second.example.com", pod_id: pod.id},
          actor: user
        )
      end
    end

    test "allows the same name on a different pod", %{
      pod: first_pod,
      cluster: cluster,
      user: user
    } do
      Domain.create!(
        %{name: "shared.example.com", pod_id: first_pod.id},
        actor: user
      )

      other_pod =
        Pod.create!(
          %{
            name: "Other Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # The same domain name can be attached to a different pod.
      assert {:ok, _domain} =
               Domain.create(
                 %{name: "shared.example.com", pod_id: other_pod.id},
                 actor: user
               )
    end
  end

  describe "read" do
    test "get_by_id returns the domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "read.example.com", pod_id: pod.id}, actor: user)

      found = Domain.get_by_id!(domain.id, actor: user)
      assert found.id == domain.id
    end

    test "get_by_pod returns domains for that pod", %{pod: pod, user: user} do
      Domain.create!(%{name: "by-pod.example.com", pod_id: pod.id}, actor: user)

      results = Domain.get_by_pod!(pod.id, actor: user)
      assert Enum.any?(results, &(&1.pod_id == pod.id))
    end
  end

  describe "update" do
    test "updates status, certificate_secret_name, and status_message", %{
      pod: pod,
      user: user
    } do
      domain =
        Domain.create!(%{name: "update.example.com", pod_id: pod.id},
          actor: user
        )

      updated =
        Domain.update!(
          domain,
          %{
            status: :verified,
            certificate_secret_name: "update-example-com-tls",
            status_message: "CNAME verified, cert requested"
          },
          actor: user
        )

      assert updated.status == :verified
      assert updated.certificate_secret_name == "update-example-com-tls"
      assert updated.status_message == "CNAME verified, cert requested"
    end
  end

  describe "ownership policies" do
    test "only the owner can read a domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "owned.example.com", pod_id: pod.id},
          actor: user
        )

      other = Ash.Seed.seed!(User, %{email: "other-user@example.com"})

      # Owner can read
      assert %Domain{} = Domain.get_by_id!(domain.id, actor: user)

      # Non-owner: Ash read policies filter the record out rather than forbidding,
      # so the get resolves to a not-found error.
      assert_raise Invalid, ~r/record not found/, fn ->
        Domain.get_by_id!(domain.id, actor: other)
      end
    end

    test "non-owner cannot update a domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "no-touch.example.com", pod_id: pod.id},
          actor: user
        )

      other = Ash.Seed.seed!(User, %{email: "toucher@example.com"})

      assert_raise Ash.Error.Forbidden, fn ->
        Domain.update!(domain, %{status: :active}, actor: other)
      end
    end
  end

  describe "destroy" do
    test "deletes a domain", %{pod: pod, user: user} do
      domain =
        Domain.create!(%{name: "destroy.example.com", pod_id: pod.id},
          actor: user
        )

      Domain.destroy!(domain, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Domain.get_by_id!(domain.id, actor: user)
      end
    end
  end
end
