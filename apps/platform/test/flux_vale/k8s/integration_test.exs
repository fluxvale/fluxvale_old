defmodule FluxVale.K8s.IntegrationTest do
  @moduledoc """
  End-to-end integration test against the local kind cluster.

  This test creates a full application stack:
  1. Namespace
  2. Secret (env vars)
  3. PVC (storage)
  4. Deployment (nginx with resources)
  5. Service (ClusterIP)
  6. IngressRoute (Traefik)

  Run with: `mix test --include k8s_integration`
  """

  use FluxVale.K8sCase, async: false

  alias FluxVale.K8s.Resources.Deployment
  alias FluxVale.K8s.Resources.Ingress
  alias FluxVale.K8s.Resources.Namespace
  alias FluxVale.K8s.Resources.PersistentVolumeClaim
  alias FluxVale.K8s.Resources.Secret
  alias FluxVale.K8s.Resources.Service

  @tag :k8s_integration
  test "full application lifecycle on kind cluster", %{conn: conn} do
    # Use a unique prefix for this test run
    prefix = "integration-#{System.monotonic_time(:millisecond)}"
    ns = "#{prefix}-ns"

    # Clean up function for test completion
    on_exit(fn ->
      # Cleanup in reverse order
      Ingress.delete(conn, ns, "#{prefix}-ingress")
      Service.delete(conn, ns, "#{prefix}-service")
      Deployment.delete(conn, ns, "#{prefix}-app")
      Secret.delete(conn, ns, "#{prefix}-secret")
      PersistentVolumeClaim.delete(conn, ns, "#{prefix}-pvc")
      Namespace.delete(conn, ns)
    end)

    # Step 1: Create namespace
    {:ok, namespace} = Namespace.create(conn, ns)
    assert namespace["metadata"]["name"] == ns

    # Step 2: Create Secret with environment variables
    {:ok, secret} =
      Secret.create(conn, ns, "#{prefix}-secret", %{
        "DATABASE_URL" => "postgres://user:pass@localhost/db",
        "API_KEY" => "test-secret-key"
      })

    assert secret["metadata"]["name"] == "#{prefix}-secret"

    # Step 3: Create PVC for storage
    {:ok, pvc} =
      PersistentVolumeClaim.create(conn, ns, "#{prefix}-pvc", %{
        size: "1Gi",
        access_mode: "ReadWriteOnce"
      })

    assert pvc["metadata"]["name"] == "#{prefix}-pvc"

    # Wait for PVC to be bound (may take a moment in kind)
    :ok = PersistentVolumeClaim.wait_for_bound(conn, ns, "#{prefix}-pvc", timeout_ms: 30_000)

    # Step 4: Create Deployment
    {:ok, deployment} =
      Deployment.create(conn, ns, "#{prefix}-app", %{
        image: "nginx:alpine",
        port: 80,
        replicas: 1,
        cpu: 0.25,
        memory: 128,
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

    # Step 5: Create Service
    {:ok, service} =
      Service.create(conn, ns, "#{prefix}-service", %{
        port: 80,
        target_port: 80,
        selector: %{"app.kubernetes.io/name" => "#{prefix}-app"}
      })

    assert service["metadata"]["name"] == "#{prefix}-service"

    # Step 6: Create IngressRoute
    {:ok, ingress} =
      Ingress.create(conn, ns, "#{prefix}-ingress", %{
        subdomain: "#{prefix}-test",
        service_name: "#{prefix}-service",
        service_port: 80,
        tls: false
      })

    assert ingress["metadata"]["name"] == "#{prefix}-ingress"

    # Verify all resources exist
    assert Namespace.exists?(conn, ns)
    assert Secret.exists?(conn, ns, "#{prefix}-secret")
    assert {:ok, "Bound"} = PersistentVolumeClaim.status(conn, ns, "#{prefix}-pvc")

    # Scale the deployment
    {:ok, _scaled} = Deployment.scale(conn, ns, "#{prefix}-app", 2)
    :ok = Deployment.wait_for_ready(conn, ns, "#{prefix}-app", timeout_ms: 60_000)

    {:ok, scaled_status} = Deployment.status(conn, ns, "#{prefix}-app")
    assert scaled_status.replicas == 2
    assert scaled_status.ready == 2

    # Perform rolling restart
    {:ok, _restarted} = Deployment.restart(conn, ns, "#{prefix}-app")

    # Cleanup handled by on_exit
    :ok
  end
end
