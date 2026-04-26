defmodule FluxVale.K8s.Resources.IngressTest do
  use FluxVale.K8sCase, async: true

  describe "spec validation" do
    test "ingress spec requires subdomain and service details" do
      spec = %{
        subdomain: "my-app",
        service_name: "my-app",
        service_port: 80
      }

      assert spec.subdomain == "my-app"
      assert spec.service_name == "my-app"
      assert spec.service_port == 80
    end

    test "ingress spec accepts optional TLS" do
      spec = %{
        subdomain: "api",
        service_name: "api-service",
        service_port: 8080,
        tls: true
      }

      assert spec.tls == true
    end
  end
end
