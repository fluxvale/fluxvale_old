defmodule FluxVale.K8s.NamespaceIntegrationTest do
  @moduledoc """
  Namespace lifecycle integration tests.

  Tests CRUD operations for Kubernetes Namespaces.
  """

  use FluxVale.K8sCase, async: false

  alias FluxVale.K8s.Client
  alias FluxVale.K8s.Resources.Namespace

  @tag :k8s_integration
  test "creates, gets, and deletes a namespace" do
    {:ok, conn} = Client.kubeconfig()

    ns_name = "test-ns-#{System.monotonic_time(:millisecond)}"

    # Create namespace
    {:ok, created} = Namespace.create(conn, ns_name, %{labels: %{"test" => "true"}})
    assert created["metadata"]["name"] == ns_name
    assert created["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
    assert created["metadata"]["labels"]["test"] == "true"

    # Verify it exists
    assert Namespace.exists?(conn, ns_name) == true

    # Get the namespace
    {:ok, got} = Namespace.get(conn, ns_name)
    assert got["metadata"]["name"] == ns_name

    # Check status
    {:ok, status} = Namespace.status(conn, ns_name)
    assert status == "Active"

    # Delete the namespace
    assert :ok = Namespace.delete(conn, ns_name)

    # Eventually verify it's gone
    eventually(fn ->
      case Namespace.get(conn, ns_name) do
        {:error, %{reason: :not_found}} -> true
        {:ok, ns} -> get_in(ns, ["status", "phase"]) == "Terminating"
        _other -> false
      end
    end)
  end

  @tag :k8s_integration
  test "returns not_found error for non-existent namespace" do
    {:ok, conn} = Client.kubeconfig()

    assert {:error, error} =
             Namespace.get(conn, "definitely-does-not-exist-#{:rand.uniform(999_999)}")

    assert error.reason == :not_found
  end

  @tag :k8s_integration
  test "create is idempotent - returns ok for existing namespace", %{namespace: ns} do
    {:ok, conn} = Client.kubeconfig()

    # Namespace already exists from setup
    assert {:ok, _existing} = Namespace.create(conn, ns)
  end

  # Helper for polling in async tests
  defp eventually(fun, retries \\ 30, delay_ms \\ 100) do
    case fun.() do
      true ->
        :ok

      false when retries > 0 ->
        Process.sleep(delay_ms)
        eventually(fun, retries - 1, delay_ms)

      false ->
        raise "eventually timeout"
    end
  end
end
