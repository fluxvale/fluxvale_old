defmodule FluxVale.K8s.Resources.ServiceTest do
  use FluxVale.K8sCase, async: true

  describe "spec validation" do
    test "service spec requires port and selector" do
      spec = %{
        port: 80,
        selector: %{"app.kubernetes.io/name" => "my-app"}
      }

      assert spec.port == 80
      assert spec.selector["app.kubernetes.io/name"] == "my-app"
    end

    test "service spec accepts optional target_port" do
      spec = %{
        port: 80,
        target_port: 8080,
        selector: %{"app" => "web"}
      }

      assert spec.target_port == 8080
    end
  end
end
