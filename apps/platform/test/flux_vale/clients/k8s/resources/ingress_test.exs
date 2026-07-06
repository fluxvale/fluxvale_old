defmodule FluxVale.Clients.K8s.Resources.IngressTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Ingress

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    {:ok, kubeconfig: %{}, namespace: "test-ns"}
  end

  describe "create/4" do
    test "creates IngressRoute for local dev (no TLS)", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "traefik.io/v1alpha1"
        assert manifest["kind"] == "IngressRoute"
        assert manifest["metadata"]["name"] == "my-app-ingress"

        # Check spec
        spec = manifest["spec"]
        assert spec["entryPoints"] == ["web"]
        refute spec["tls"]

        [route] = spec["routes"]
        assert route["match"] == "Host(`my-app.localhost`)"
        assert route["kind"] == "Rule"

        [service] = route["services"]
        assert service["name"] == "my-app-svc"
        assert service["port"] == 80

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        subdomain: "my-app",
        service_name: "my-app-svc",
        service_port: 80,
        tls: false
      }

      assert {:ok, ingress} = Ingress.create(kubeconfig, ns, "my-app-ingress", spec)
      assert ingress["metadata"]["name"] == "my-app-ingress"
    end

    test "creates IngressRoute with TLS enabled", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        spec = manifest["spec"]
        assert spec["entryPoints"] == ["websecure"]
        assert spec["tls"]["certResolver"] == "letsencrypt"

        [route] = spec["routes"]
        assert route["match"] == "Host(`my-app.localhost`)"

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        subdomain: "my-app",
        service_name: "my-app-svc",
        service_port: 443,
        tls: true
      }

      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "my-app-ingress", spec)
    end

    test "uses tls.secretName when tls_secret_name is provided", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        spec = manifest["spec"]
        assert spec["entryPoints"] == ["websecure"]
        assert spec["tls"]["secretName"] == "wildcard-fluxvale-app-tls"
        refute spec["tls"]["certResolver"]

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        subdomain: "my-app",
        service_name: "my-app-svc",
        service_port: 80,
        tls: true,
        tls_secret_name: "wildcard-fluxvale-app-tls",
        domain: "fluxvale.app"
      }

      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "my-app-ingress", spec)
    end

    test "returns ok when ingress already exists", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-ingress"}}}}
      end)

      spec = %{subdomain: "test", service_name: "svc", service_port: 80, tls: false}
      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "existing-ingress", spec)
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      spec = %{subdomain: "test", service_name: "svc", service_port: 80, tls: false}

      assert {:error, %Error{reason: :forbidden}} =
               Ingress.create(kubeconfig, ns, "forbidden-ingress", spec)
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:error, %{reason: :econnrefused}}
      end)

      spec = %{subdomain: "test", service_name: "svc", service_port: 80, tls: false}

      assert {:error, %Error{reason: :connection_error}} =
               Ingress.create(kubeconfig, ns, "unreachable-ingress", spec)
    end
  end

  describe "get/3" do
    test "returns ingress on success", %{kubeconfig: kubeconfig, namespace: ns} do
      ingress = %{
        "metadata" => %{"name" => "my-ingress", "namespace" => ns},
        "spec" => %{"entryPoints" => ["web"]}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-ingress" ->
        {:ok, %{status: 200, body: ingress}}
      end)

      assert {:ok, got} = Ingress.get(kubeconfig, ns, "my-ingress")
      assert got["metadata"]["name"] == "my-ingress"
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-ingress" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} = Ingress.get(kubeconfig, ns, "missing-ingress")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "error-ingress" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Ingress.get(kubeconfig, ns, "error-ingress")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "unreachable-ingress" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Ingress.get(kubeconfig, ns, "unreachable-ingress")
    end
  end

  describe "upsert/4" do
    test "updates ingress with new spec", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["name"] == "my-ingress"

        route = hd(manifest["spec"]["routes"])
        assert Map.get(route, "match") == "Host(`updated.localhost`)"

        {:ok, %{status: 200, body: manifest}}
      end)

      spec = %{subdomain: "updated", service_name: "new-svc", service_port: 8080, tls: false}
      assert {:ok, _result} = Ingress.upsert(kubeconfig, ns, "my-ingress", spec)
    end
  end

  describe "delete/3" do
    test "deletes ingress successfully", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "my-ingress" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = Ingress.delete(kubeconfig, ns, "my-ingress")
    end

    test "returns ok when deletion initiated (202)", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "terminating-ingress" ->
        {:ok, %{status: 202}}
      end)

      assert :ok = Ingress.delete(kubeconfig, ns, "terminating-ingress")
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "missing-ingress" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Ingress.delete(kubeconfig, ns, "missing-ingress")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "error-ingress" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Ingress.delete(kubeconfig, ns, "error-ingress")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "unreachable-ingress" ->
        {:error, %{reason: :timeout}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Ingress.delete(kubeconfig, ns, "unreachable-ingress")
    end
  end

  describe "host match building" do
    test "builds localhost host match", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        route = hd(manifest["spec"]["routes"])
        assert route["match"] == "Host(`myapp.localhost`)"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{subdomain: "myapp", service_name: "svc", service_port: 80, tls: false}
      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "test", spec)
    end

    test "builds host match with different subdomain", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        route = hd(manifest["spec"]["routes"])
        assert route["match"] == "Host(`api.localhost`)"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{subdomain: "api", service_name: "api-svc", service_port: 8080, tls: false}
      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "api-test", spec)
    end
  end

  describe "custom-host routing (standalone IngressRoute per domain)" do
    test "matches the explicit host and references the per-domain cert secret", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        spec = manifest["spec"]
        assert spec["entryPoints"] == ["websecure"]
        assert spec["tls"]["secretName"] == "myapp-example-com-tls"

        [route] = spec["routes"]
        assert route["match"] == "Host(`myapp.example.com`)"

        [service] = route["services"]
        assert service["name"] == "app"
        assert service["port"] == 80

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        host: "myapp.example.com",
        service_name: "app",
        service_port: 80,
        tls: true,
        tls_secret_name: "myapp-example-com-tls"
      }

      assert {:ok, _result} =
               Ingress.create(kubeconfig, ns, "app-ingress-myapp-example-com", spec)
    end

    test ":host takes precedence over :subdomain/:domain", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        route = hd(manifest["spec"]["routes"])
        assert route["match"] == "Host(`custom.example.com`)"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        host: "custom.example.com",
        subdomain: "ignored",
        domain: "ignored.com",
        service_name: "app",
        service_port: 80,
        tls: false
      }

      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "custom-ingress", spec)
    end

    test "escapes backticks in a custom host", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        route = hd(manifest["spec"]["routes"])
        # A backtick is escaped to prevent Traefik rule injection
        assert route["match"] == "Host(`evil\\`.example.com`)"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{host: "evil`.example.com", service_name: "app", service_port: 80, tls: false}
      assert {:ok, _result} = Ingress.create(kubeconfig, ns, "evil-ingress", spec)
    end
  end
end
