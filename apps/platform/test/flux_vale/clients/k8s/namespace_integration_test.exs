defmodule FluxVale.Clients.K8s.NamespaceIntegrationTest do
  @moduledoc """
  Namespace lifecycle integration tests.

  Tests CRUD operations for Kubernetes Namespaces.
  """

  use FluxVale.Clients.K8sCase, async: false

  alias FluxVale.Clients.K8s.Resources.Namespace

  @tag :k8s_integration
  test "creates, gets, and deletes a namespace", %{conn: conn} do
    ns_name = "test-ns-#{System.monotonic_time(:millisecond)}"

    # Create namespace
    {:ok, created} = Namespace.create(conn, ns_name, %{labels: %{"test" => "true"}})
    assert created["metadata"]["name"] == ns_name
    assert created["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
    assert created["metadata"]["labels"]["test"] == "true"

    # Verify it exists
    assert {:ok, true} = Namespace.exists?(conn, ns_name)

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
  test "returns not_found error for non-existent namespace", %{conn: conn} do
    random_suffix =
      8
      |> :crypto.strong_rand_bytes()
      |> Base.encode16(case: :lower)

    assert {:error, error} =
             Namespace.get(conn, "definitely-does-not-exist-#{random_suffix}")

    assert error.reason == :not_found
  end

  @tag :k8s_integration
  test "create is idempotent - returns ok for existing namespace", %{conn: conn, namespace: ns} do
    # Namespace already exists from setup
    assert {:ok, _existing} = Namespace.create(conn, ns)
  end
end
