defmodule FluxVale.Clients.K8s.Resources.ServiceTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Service

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    {:ok, kubeconfig: %{}, namespace: "test-ns"}
  end

  describe "create/4" do
    test "creates ClusterIP service with correct spec", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "v1"
        assert manifest["kind"] == "Service"
        assert manifest["metadata"]["name"] == "my-service"
        assert manifest["spec"]["type"] == "ClusterIP"
        assert manifest["spec"]["selector"]["app.kubernetes.io/name"] == "my-app"

        assert manifest["spec"]["ports"] == [
                 %{"port" => 80, "targetPort" => 8080, "protocol" => "TCP"}
               ]

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{selector: %{"app.kubernetes.io/name" => "my-app"}, port: 80, target_port: 8080}
      assert {:ok, service} = Service.create(kubeconfig, ns, "my-service", spec)
      assert service["metadata"]["name"] == "my-service"
    end

    test "creates service with standard labels", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
        assert manifest["metadata"]["labels"]["app.kubernetes.io/name"] == "labeled-svc"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        selector: %{"app" => "test"},
        port: 80,
        target_port: 8080
      }

      assert {:ok, _result} = Service.create(kubeconfig, ns, "labeled-svc", spec)
    end

    test "returns ok when service already exists", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-svc"}}}}
      end)

      spec = %{selector: %{"app" => "test"}, port: 80, target_port: 8080}
      assert {:ok, _result} = Service.create(kubeconfig, ns, "existing-svc", spec)
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      spec = %{selector: %{"app" => "test"}, port: 80, target_port: 8080}

      assert {:error, %Error{reason: :forbidden}} =
               Service.create(kubeconfig, ns, "forbidden-svc", spec)
    end
  end

  describe "get/3" do
    test "returns service on success", %{kubeconfig: kubeconfig, namespace: ns} do
      service = %{
        "metadata" => %{"name" => "my-service", "namespace" => ns},
        "spec" => %{"type" => "ClusterIP", "clusterIP" => "10.0.0.1"}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-service" ->
        {:ok, %{status: 200, body: service}}
      end)

      assert {:ok, got} = Service.get(kubeconfig, ns, "my-service")
      assert got["spec"]["clusterIP"] == "10.0.0.1"
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-svc" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} = Service.get(kubeconfig, ns, "missing-svc")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "error-svc" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Service.get(kubeconfig, ns, "error-svc")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "unreachable-svc" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Service.get(kubeconfig, ns, "unreachable-svc")
    end
  end

  describe "upsert/4" do
    test "updates service with new spec", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["name"] == "my-service"

        assert manifest["spec"]["ports"] == [
                 %{"port" => 443, "targetPort" => 8443, "protocol" => "TCP"}
               ]

        {:ok, %{status: 200, body: manifest}}
      end)

      spec = %{selector: %{"app" => "test"}, port: 443, target_port: 8443}
      assert {:ok, _result} = Service.upsert(kubeconfig, ns, "my-service", spec)
    end
  end

  describe "delete/3" do
    test "deletes service successfully", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "my-service" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = Service.delete(kubeconfig, ns, "my-service")
    end

    test "returns ok when deletion initiated", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "terminating-svc" ->
        {:ok, %{status: 202}}
      end)

      assert :ok = Service.delete(kubeconfig, ns, "terminating-svc")
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "missing-svc" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} = Service.delete(kubeconfig, ns, "missing-svc")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "error-svc" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Service.delete(kubeconfig, ns, "error-svc")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "unreachable-svc" ->
        {:error, %{reason: :timeout}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Service.delete(kubeconfig, ns, "unreachable-svc")
    end
  end

  describe "build_manifest/3" do
    test "manifest has required fields", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "v1"
        assert manifest["kind"] == "Service"
        assert manifest["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
        assert manifest["spec"]["selector"]["app.kubernetes.io/name"] == "test-app"
        assert manifest["spec"]["type"] == "ClusterIP"

        [port] = manifest["spec"]["ports"]
        assert port["port"] == 80
        assert port["targetPort"] == 8080
        assert port["protocol"] == "TCP"

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{selector: %{"app.kubernetes.io/name" => "test-app"}, port: 80, target_port: 8080}
      assert {:ok, _result} = Service.create(kubeconfig, ns, "test-manifest", spec)
    end
  end
end
