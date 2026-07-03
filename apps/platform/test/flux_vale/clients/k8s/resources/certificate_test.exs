defmodule FluxVale.Clients.K8s.Resources.CertificateTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Certificate

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    {:ok, kubeconfig: %{}, namespace: "test-ns"}
  end

  describe "create/4" do
    test "creates a cert-manager Certificate CRD with correct manifest", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "cert-manager.io/v1"
        assert manifest["kind"] == "Certificate"
        assert manifest["metadata"]["name"] == "myapp-example-com"
        assert manifest["metadata"]["namespace"] == ns

        labels = manifest["metadata"]["labels"]
        assert labels["app.kubernetes.io/managed-by"] == "fluxvale"
        assert labels["app.kubernetes.io/name"] == "myapp-example-com"

        spec = manifest["spec"]
        assert spec["secretName"] == "myapp-example-com-tls"
        assert spec["dnsNames"] == ["myapp.example.com"]

        assert spec["issuerRef"] == %{
                 "name" => "letsencrypt-production-http01",
                 "kind" => "ClusterIssuer"
               }

        {:ok, %{status: 201, body: manifest}}
      end)

      cert_spec = %{
        domain: "myapp.example.com",
        secret_name: "myapp-example-com-tls",
        issuer: "letsencrypt-production-http01"
      }

      assert {:ok, result} = Certificate.create(kubeconfig, ns, "myapp-example-com", cert_spec)
      assert result["metadata"]["name"] == "myapp-example-com"
    end

    test "allows overriding the issuer kind", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["spec"]["issuerRef"]["kind"] == "Issuer"
        {:ok, %{status: 201, body: manifest}}
      end)

      cert_spec = %{
        domain: "a.io",
        secret_name: "a-tls",
        issuer: "self-signed",
        issuer_kind: "Issuer"
      }

      assert {:ok, _result} = Certificate.create(kubeconfig, ns, "a", cert_spec)
    end

    test "returns ok when Certificate already exists (200)", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing"}}}}
      end)

      cert_spec = %{domain: "a.io", secret_name: "a-tls", issuer: "issuer"}

      assert {:ok, _result} = Certificate.create(kubeconfig, ns, "existing", cert_spec)
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      cert_spec = %{domain: "a.io", secret_name: "a-tls", issuer: "issuer"}

      assert {:error, %Error{reason: :forbidden}} =
               Certificate.create(kubeconfig, ns, "forbidden-cert", cert_spec)
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:error, %{reason: :econnrefused}}
      end)

      cert_spec = %{domain: "a.io", secret_name: "a-tls", issuer: "issuer"}

      assert {:error, %Error{reason: :connection_error}} =
               Certificate.create(kubeconfig, ns, "unreachable-cert", cert_spec)
    end
  end

  describe "get/3" do
    test "returns the Certificate on 200", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, ^ns, "myapp-example-com" ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "myapp-example-com"}}}}
      end)

      assert {:ok, cert} = Certificate.get(kubeconfig, ns, "myapp-example-com")
      assert cert["metadata"]["name"] == "myapp-example-com"
    end

    test "returns not_found on 404", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Certificate.get(kubeconfig, ns, "missing-cert")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Certificate.get(kubeconfig, ns, "error-cert")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Certificate.get(kubeconfig, ns, "unreachable-cert")
    end
  end

  describe "delete/3" do
    test "returns :ok on 200", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, ^ns, "myapp-example-com" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = Certificate.delete(kubeconfig, ns, "myapp-example-com")
    end

    test "returns :ok on 202 (deletion initiated)", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, _name ->
        {:ok, %{status: 202}}
      end)

      assert :ok = Certificate.delete(kubeconfig, ns, "some-cert")
    end

    test "returns not_found on 404", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, _name ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Certificate.delete(kubeconfig, ns, "missing-cert")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, _name ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Certificate.delete(kubeconfig, ns, "error-cert")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, _name ->
        {:error, %{reason: :timeout}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Certificate.delete(kubeconfig, ns, "unreachable-cert")
    end
  end

  describe "ready_status/3" do
    test "returns the Ready condition status when True", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:ok,
         %{
           status: 200,
           body: %{
             "status" => %{
               "conditions" => [
                 %{"type" => "Ready", "status" => "True"},
                 %{"type" => "Issuing", "status" => "False"}
               ]
             }
           }
         }}
      end)

      assert {:ok, "True"} = Certificate.ready_status(kubeconfig, ns, "myapp-example-com")
    end

    test "returns nil when no Ready condition present", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:ok, %{status: 200, body: %{"status" => %{"conditions" => []}}}}
      end)

      assert {:ok, nil} = Certificate.ready_status(kubeconfig, ns, "myapp-example-com")
    end

    test "returns nil when Certificate has no status yet", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "myapp-example-com"}}}}
      end)

      assert {:ok, nil} = Certificate.ready_status(kubeconfig, ns, "myapp-example-com")
    end

    test "propagates error from get", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, _name ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Certificate.ready_status(kubeconfig, ns, "missing-cert")
    end
  end
end
