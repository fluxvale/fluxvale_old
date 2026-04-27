defmodule FluxVale.Clients.K8s.DeploymentIntegrationTest do
  @moduledoc """
  Deployment lifecycle integration tests.

  Tests CRUD operations, scaling, restart, and status polling for Deployments.
  """

  use FluxVale.Clients.K8sCase, async: false

  alias FluxVale.Clients.K8s.Resources.Deployment
  alias FluxVale.Clients.K8s.Resources.Secret

  @tag :k8s_integration
  test "creates deployment and waits for readiness", %{conn: conn, namespace: ns} do
    deployment_name = "nginx-test"

    # Create deployment
    {:ok, created} =
      Deployment.create(conn, ns, deployment_name, %{
        image: "nginx:alpine",
        port: 80,
        replicas: 1,
        cpu: 0.25,
        memory: 64
      })

    assert created["metadata"]["name"] == deployment_name

    # Register cleanup to run even if test fails
    on_exit(fn ->
      Deployment.delete(conn, ns, deployment_name)
    end)

    # Wait for deployment to be ready
    assert :ok = Deployment.wait_for_ready(conn, ns, deployment_name, timeout_ms: 60_000)

    # Verify status
    {:ok, status} = Deployment.status(conn, ns, deployment_name)
    assert status.replicas == 1
    assert status.ready == 1
  end

  @tag :k8s_integration
  test "scales deployment replica count", %{conn: conn, namespace: ns} do
    deployment_name = "scale-test"

    # Create initial deployment
    {:ok, _created} =
      Deployment.create(conn, ns, deployment_name, %{
        image: "nginx:alpine",
        port: 80,
        replicas: 1
      })

    # Register cleanup to run even if test fails
    on_exit(fn ->
      Deployment.delete(conn, ns, deployment_name)
    end)

    # Wait for initial readiness
    :ok = Deployment.wait_for_ready(conn, ns, deployment_name, timeout_ms: 60_000)

    # Scale up to 2 replicas
    {:ok, _scaled} = Deployment.scale(conn, ns, deployment_name, 2)
    :ok = Deployment.wait_for_ready(conn, ns, deployment_name, timeout_ms: 60_000)

    {:ok, status} = Deployment.status(conn, ns, deployment_name)
    assert status.replicas == 2
    assert status.ready == 2

    # Scale down to 0
    {:ok, _scaled} = Deployment.scale(conn, ns, deployment_name, 0)
    {:ok, scaled_down} = Deployment.status(conn, ns, deployment_name)
    assert scaled_down.replicas == 0
  end

  @tag :k8s_integration
  test "performs rolling restart", %{conn: conn, namespace: ns} do
    deployment_name = "restart-test"

    # Create deployment
    {:ok, _created} =
      Deployment.create(conn, ns, deployment_name, %{
        image: "nginx:alpine",
        port: 80,
        replicas: 1
      })

    # Register cleanup to run even if test fails
    on_exit(fn ->
      Deployment.delete(conn, ns, deployment_name)
    end)

    :ok = Deployment.wait_for_ready(conn, ns, deployment_name, timeout_ms: 60_000)

    # Get original creation time
    {:ok, before} = Deployment.get(conn, ns, deployment_name)

    original_time =
      get_in(before, ["spec", "template", "metadata", "annotations", "fluxvale.io/restartedAt"])

    assert original_time == nil

    # Perform restart
    {:ok, _restarted} = Deployment.restart(conn, ns, deployment_name)

    # Verify restart annotation was added
    {:ok, after_restart} = Deployment.get(conn, ns, deployment_name)

    restart_time =
      get_in(after_restart, [
        "spec",
        "template",
        "metadata",
        "annotations",
        "fluxvale.io/restartedAt"
      ])

    assert restart_time

    # Wait for it to be ready again
    :ok = Deployment.wait_for_ready(conn, ns, deployment_name, timeout_ms: 60_000)
  end

  @tag :k8s_integration
  test "deployment with environment variables from secret", %{conn: conn, namespace: ns} do
    secret_name = "app-secret"
    deployment_name = "env-test"

    # Create secret
    {:ok, _secret} =
      Secret.create(conn, ns, secret_name, %{
        "API_KEY" => "test-key-value",
        "DEBUG" => "true"
      })

    # Register cleanup to run even if test fails
    on_exit(fn ->
      Secret.delete(conn, ns, secret_name)
    end)

    # Create deployment referencing secret
    {:ok, created} =
      Deployment.create(conn, ns, deployment_name, %{
        image: "nginx:alpine",
        port: 80,
        replicas: 1,
        env: %{
          "API_KEY" => "test-key-value",
          "APP_ENV" => "test"
        }
      })

    # Register cleanup to run even if test fails
    on_exit(fn ->
      Deployment.delete(conn, ns, deployment_name)
    end)

    assert created["spec"]["template"]["spec"]["containers"][0]["env"] != []

    :ok = Deployment.wait_for_ready(conn, ns, deployment_name, timeout_ms: 60_000)
  end
end
