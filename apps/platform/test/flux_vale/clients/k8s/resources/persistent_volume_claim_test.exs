defmodule FluxVale.Clients.K8s.Resources.PersistentVolumeClaimTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.PersistentVolumeClaim

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    {:ok, kubeconfig: %{}, namespace: "test-ns"}
  end

  describe "create/4" do
    test "creates PVC with default storage class", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "v1"
        assert manifest["kind"] == "PersistentVolumeClaim"
        assert manifest["metadata"]["name"] == "my-pvc"

        spec = manifest["spec"]
        assert spec["accessModes"] == ["ReadWriteOnce"]
        assert spec["resources"]["requests"]["storage"] == "1Gi"
        refute spec["storageClassName"]

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{size: "1Gi"}
      assert {:ok, pvc} = PersistentVolumeClaim.create(kubeconfig, ns, "my-pvc", spec)
      assert pvc["metadata"]["name"] == "my-pvc"
    end

    test "creates PVC with custom size", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["spec"]["resources"]["requests"]["storage"] == "10Gi"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{size: "10Gi"}
      assert {:ok, _result} = PersistentVolumeClaim.create(kubeconfig, ns, "large-pvc", spec)
    end

    test "returns ok when PVC already exists", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-pvc"}}}}
      end)

      spec = %{size: "1Gi"}
      assert {:ok, _result} = PersistentVolumeClaim.create(kubeconfig, ns, "existing-pvc", spec)
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      spec = %{size: "1Gi"}

      assert {:error, %Error{reason: :forbidden}} =
               PersistentVolumeClaim.create(kubeconfig, ns, "forbidden-pvc", spec)
    end
  end

  describe "get/3" do
    test "returns PVC on success", %{kubeconfig: kubeconfig, namespace: ns} do
      pvc = %{
        "metadata" => %{"name" => "my-pvc", "namespace" => ns},
        "spec" => %{"resources" => %{"requests" => %{"storage" => "1Gi"}}},
        "status" => %{"phase" => "Bound"}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-pvc" ->
        {:ok, %{status: 200, body: pvc}}
      end)

      assert {:ok, got} = PersistentVolumeClaim.get(kubeconfig, ns, "my-pvc")
      assert got["status"]["phase"] == "Bound"
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-pvc" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               PersistentVolumeClaim.get(kubeconfig, ns, "missing-pvc")
    end
  end

  describe "delete/3" do
    test "deletes PVC successfully", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "my-pvc" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = PersistentVolumeClaim.delete(kubeconfig, ns, "my-pvc")
    end

    test "returns ok when deletion initiated (202)", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "terminating-pvc" ->
        {:ok, %{status: 202}}
      end)

      assert :ok = PersistentVolumeClaim.delete(kubeconfig, ns, "terminating-pvc")
    end

    test "returns not_found error", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "missing-pvc" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               PersistentVolumeClaim.delete(kubeconfig, ns, "missing-pvc")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "error-pvc" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               PersistentVolumeClaim.delete(kubeconfig, ns, "error-pvc")
    end
  end

  describe "status/3" do
    test "returns phase when PVC is bound", %{kubeconfig: kubeconfig, namespace: ns} do
      pvc = %{
        "metadata" => %{"name" => "my-pvc"},
        "status" => %{"phase" => "Bound"}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-pvc" ->
        {:ok, %{status: 200, body: pvc}}
      end)

      assert {:ok, "Bound"} = PersistentVolumeClaim.status(kubeconfig, ns, "my-pvc")
    end

    test "returns phase when PVC is pending", %{kubeconfig: kubeconfig, namespace: ns} do
      pvc = %{
        "metadata" => %{"name" => "my-pvc"},
        "status" => %{"phase" => "Pending"}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-pvc" ->
        {:ok, %{status: 200, body: pvc}}
      end)

      assert {:ok, "Pending"} = PersistentVolumeClaim.status(kubeconfig, ns, "my-pvc")
    end

    test "returns error when PVC not found", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-pvc" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               PersistentVolumeClaim.status(kubeconfig, ns, "missing-pvc")
    end
  end

  describe "upsert/4" do
    test "updates PVC by calling create", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["name"] == "my-pvc"
        assert manifest["spec"]["resources"]["requests"]["storage"] == "5Gi"
        {:ok, %{status: 200, body: manifest}}
      end)

      spec = %{size: "5Gi"}
      assert {:ok, _result} = PersistentVolumeClaim.upsert(kubeconfig, ns, "my-pvc", spec)
    end
  end

  describe "wait_for_bound/4" do
    test "returns ok when PVC is already bound", %{kubeconfig: kubeconfig, namespace: ns} do
      pvc = %{
        "metadata" => %{"name" => "my-pvc"},
        "status" => %{"phase" => "Bound"}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-pvc" ->
        {:ok, %{status: 200, body: pvc}}
      end)

      assert :ok =
               PersistentVolumeClaim.wait_for_bound(kubeconfig, ns, "my-pvc", poll_interval_ms: 10)
    end

    test "returns timeout when PVC doesn't become bound", %{kubeconfig: kubeconfig, namespace: ns} do
      pvc = %{
        "metadata" => %{"name" => "my-pvc"},
        "status" => %{"phase" => "Pending"}
      }

      stub(Kubereq, :get, fn _req, _ns, "my-pvc" ->
        {:ok, %{status: 200, body: pvc}}
      end)

      assert {:error, %Error{reason: :timeout}} =
               PersistentVolumeClaim.wait_for_bound(kubeconfig, ns, "my-pvc",
                 timeout_ms: 50,
                 poll_interval_ms: 10
               )
    end

    test "returns error when status check fails", %{kubeconfig: kubeconfig, namespace: ns} do
      stub(Kubereq, :get, fn _req, _ns, "error-pvc" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               PersistentVolumeClaim.wait_for_bound(kubeconfig, ns, "error-pvc",
                 timeout_ms: 50,
                 poll_interval_ms: 10
               )
    end
  end
end
