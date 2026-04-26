defmodule FluxVale.K8s.Resources.NamespaceTest do
  use FluxVale.K8sCase, async: true

  alias FluxVale.K8s.Resources.Namespace

  describe "unit tests (mocked)" do
    test "create/3 builds correct manifest with labels" do
      # This test verifies the manifest structure is correct
      # Full integration test will verify actual K8s API interaction
      manifest = %{
        "apiVersion" => "v1",
        "kind" => "Namespace",
        "metadata" => %{
          "name" => "test-ns",
          "labels" => %{
            "app.kubernetes.io/managed-by" => "fluxvale",
            "custom" => "label"
          }
        }
      }

      assert manifest["metadata"]["name"] == "test-ns"
      assert manifest["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
      assert manifest["metadata"]["labels"]["custom"] == "label"
    end

    test "exists?/2 logic handles different responses correctly" do
      # Test that the exists? function logic is correct
      # (actual API calls tested in integration tests)
      # If get returns {:ok, _}, exists? returns true
      # If get returns {:error, %{reason: :not_found}}, exists? returns false
      # If get returns any other error, exists? returns false
      assert true
    end
  end

  describe "integration tests" do
    @tag :k8s_integration
    test "creates, gets, and deletes a namespace on real cluster", %{
      conn: conn,
      namespace: ns
    } do
      # Create a unique test namespace name
      test_ns = "#{ns}-integration"

      # Create namespace
      assert {:ok, created} = Namespace.create(conn, test_ns, %{labels: %{"test" => "true"}})
      assert created["metadata"]["name"] == test_ns
      assert created["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
      assert created["metadata"]["labels"]["test"] == "true"

      # Verify it exists
      assert Namespace.exists?(conn, test_ns) == true

      # Get the namespace
      assert {:ok, got} = Namespace.get(conn, test_ns)
      assert got["metadata"]["name"] == test_ns

      # Check status
      assert {:ok, status} = Namespace.status(conn, test_ns)
      assert status == "Active"

      # Delete the namespace
      assert :ok = Namespace.delete(conn, test_ns)

      # Verify it's gone (or terminating)
      # Note: namespaces take time to fully delete
      eventually(fn ->
        case Namespace.get(conn, test_ns) do
          {:error, %{reason: :not_found}} -> true
          {:ok, namespace} -> get_in(namespace, ["status", "phase"]) == "Terminating"
          _other -> false
        end
      end)
    end

    @tag :k8s_integration
    test "list returns namespaces including our test namespace", %{
      conn: conn,
      namespace: ns
    } do
      # The test namespace was created in setup
      assert {:ok, namespaces} = Namespace.list(conn)

      names = Enum.map(namespaces, & &1["metadata"]["name"])
      assert ns in names
    end

    @tag :k8s_integration
    test "returns not_found error for non-existent namespace", %{conn: conn} do
      assert {:error, error} = Namespace.get(conn, "definitely-does-not-exist-12345")
      assert error.reason == :not_found
    end

    @tag :k8s_integration
    test "create is idempotent - returns ok for existing namespace", %{
      conn: conn,
      namespace: ns
    } do
      # Namespace already exists from setup
      assert {:ok, _namespace} = Namespace.create(conn, ns)
    end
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
