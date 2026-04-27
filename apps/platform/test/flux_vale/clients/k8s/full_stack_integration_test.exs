defmodule FluxVale.Clients.K8s.FullStackIntegrationTest do
  @moduledoc """
  Full application stack integration test.

  Creates a complete application with all resource types:
  - Namespace
  - Secret (env vars)
  - PVC (storage)
  - Deployment (app with resources)
  - Service (ClusterIP)
  - IngressRoute (external access)

  Run with: `mix test --include k8s_integration test/flux_vale/k8s/full_stack_integration_test.exs`
  """

  use FluxVale.Clients.K8sCase, async: false

  alias FluxVale.Clients.K8s.Resources.Deployment
  alias FluxVale.Clients.K8s.Resources.Ingress
  alias FluxVale.Clients.K8s.Resources.PersistentVolumeClaim
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.K8s.Resources.Service

  @tag :k8s_integration
  test "deploys full application stack on kind cluster", %{conn: conn, namespace: ns} do
    # Use the provided test namespace from setup
    prefix = String.replace(ns, "test-", "")

    # Clean up function for test completion
    on_exit(fn ->
      Ingress.delete(conn, ns, "#{prefix}-ingress")
      Service.delete(conn, ns, "#{prefix}-service")
      Deployment.delete(conn, ns, "#{prefix}-app")
      Secret.delete(conn, ns, "#{prefix}-secret")
      PersistentVolumeClaim.delete(conn, ns, "#{prefix}-pvc")
    end)

    # Step 1: Create Secret with environment variables
    {:ok, secret} =
      Secret.create(conn, ns, "#{prefix}-secret", %{
        "DATABASE_URL" => "postgres://user:pass@localhost/db",
        "API_KEY" => "test-secret-key"
      })

    assert secret["metadata"]["name"] == "#{prefix}-secret"

    # Step 2: Create PVC for storage
    {:ok, pvc} =
      PersistentVolumeClaim.create(conn, ns, "#{prefix}-pvc", %{
        size: "1Gi",
        access_mode: "ReadWriteOnce"
      })

    assert pvc["metadata"]["name"] == "#{prefix}-pvc"

    # Wait for PVC to be bound
    :ok = PersistentVolumeClaim.wait_for_bound(conn, ns, "#{prefix}-pvc", timeout_ms: 30_000)

    # Step 3: Create Deployment with storage mount
    {:ok, deployment} =
      Deployment.create(conn, ns, "#{prefix}-app", %{
        image: "nginx:alpine",
        port: 80,
        replicas: 1,
        cpu: 0.25,
        memory: 128,
        env: %{
          "API_KEY" => "test-secret-key",
          "APP_NAME" => "test-app"
        },
        pvc_name: "#{prefix}-pvc",
        storage_mount: "/usr/share/nginx/html/data"
      })

    assert deployment["metadata"]["name"] == "#{prefix}-app"

    # Wait for deployment to be ready
    :ok = Deployment.wait_for_ready(conn, ns, "#{prefix}-app", timeout_ms: 60_000)

    # Verify deployment status
    {:ok, status} = Deployment.status(conn, ns, "#{prefix}-app")
    assert status.replicas == 1
    assert status.ready >= 1

    # Step 4: Create Service
    {:ok, service} =
      Service.create(conn, ns, "#{prefix}-service", %{
        port: 80,
        target_port: 80,
        selector: %{"app.kubernetes.io/name" => "#{prefix}-app"}
      })

    assert service["metadata"]["name"] == "#{prefix}-service"
    assert service["spec"]["type"] == "ClusterIP"

    # Step 5: Create IngressRoute
    {:ok, ingress} =
      Ingress.create(conn, ns, "#{prefix}-ingress", %{
        subdomain: "#{prefix}-test",
        service_name: "#{prefix}-service",
        service_port: 80,
        tls: false
      })

    assert ingress["metadata"]["name"] == "#{prefix}-ingress"

    # Verify all resources exist
    assert {:ok, true} = Secret.exists?(conn, ns, "#{prefix}-secret")
    assert {:ok, "Bound"} = PersistentVolumeClaim.status(conn, ns, "#{prefix}-pvc")

    # Scale test
    {:ok, _scaled} = Deployment.scale(conn, ns, "#{prefix}-app", 2)
    :ok = Deployment.wait_for_ready(conn, ns, "#{prefix}-app", timeout_ms: 60_000)

    {:ok, scaled_status} = Deployment.status(conn, ns, "#{prefix}-app")
    assert scaled_status.replicas == 2
    assert scaled_status.ready == 2

    # Restart test
    {:ok, _restarted} = Deployment.restart(conn, ns, "#{prefix}-app")

    # Cleanup handled by on_exit
    :ok
  end
end
