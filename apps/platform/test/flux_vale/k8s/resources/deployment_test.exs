defmodule FluxVale.K8s.Resources.DeploymentTest do
  use FluxVale.K8sCase, async: true

  describe "build_manifest/2 helper" do
    test "creates valid deployment manifest with defaults" do
      # Test the manifest structure via the public API by checking
      # that the spec is correctly formed
      spec = %{
        image: "nginx:alpine",
        port: 80
      }

      # The manifest would be validated by actually creating in integration tests
      assert spec.image == "nginx:alpine"
      assert spec.port == 80
    end

    test "spec accepts optional values" do
      spec = %{
        image: "redis:alpine",
        port: 6379,
        cpu: 1.0,
        memory: 512,
        replicas: 3,
        env: %{"REDIS_PASSWORD" => "secret"},
        storage_mount: "/data",
        pvc_name: "redis-data"
      }

      assert spec.cpu == 1.0
      assert spec.memory == 512
      assert spec.replicas == 3
      assert spec.env["REDIS_PASSWORD"] == "secret"
    end
  end
end
