defmodule FluxVale.K8s.Resources.NamespaceTest do
  use FluxVale.K8sCase, async: true
  use Mimic

  alias FluxVale.K8s.Error
  alias FluxVale.K8s.Resources.Namespace

  setup do
    # Stub Kubereq.attach to return a fake request
    # This prevents actual kubeconfig validation in unit tests
    stub(Kubereq, :attach, fn req, _opts -> req end)

    # Create a minimal mock kubeconfig for unit tests
    kubeconfig = %{current_context: "test", clusters: [], users: [], contexts: []}
    {:ok, kubeconfig: kubeconfig}
  end

  describe "list/1" do
    test "returns list of namespaces on success", %{kubeconfig: kubeconfig} do
      items = [
        %{"metadata" => %{"name" => "default"}},
        %{"metadata" => %{"name" => "kube-system"}}
      ]

      expect(Kubereq, :list, fn _req ->
        {:ok, %{status: 200, body: %{"items" => items}}}
      end)

      assert {:ok, namespaces} = Namespace.list(kubeconfig)
      assert length(namespaces) == 2
      assert Enum.any?(namespaces, &(&1["metadata"]["name"] == "default"))
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :list, fn _req ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      assert {:error, %Error{reason: :forbidden}} = Namespace.list(kubeconfig)
    end

    test "returns error on connection failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :list, fn _req ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} = Namespace.list(kubeconfig)
    end
  end

  describe "get/2" do
    test "returns namespace on success", %{kubeconfig: kubeconfig} do
      namespace = %{
        "metadata" => %{"name" => "test-ns", "labels" => %{}},
        "status" => %{"phase" => "Active"}
      }

      expect(Kubereq, :get, fn _req, "test-ns" ->
        {:ok, %{status: 200, body: namespace}}
      end)

      assert {:ok, got} = Namespace.get(kubeconfig, "test-ns")
      assert got["metadata"]["name"] == "test-ns"
    end

    test "returns not_found error for 404", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "missing-ns" ->
        {:ok, %{status: 404, body: %{}}}
      end)

      assert {:error, %Error{reason: :not_found}} = Namespace.get(kubeconfig, "missing-ns")
    end

    test "returns error on other status codes", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "error-ns" ->
        {:ok, %{status: 500, body: %{"message" => "Internal error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Namespace.get(kubeconfig, "error-ns")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "unreachable-ns" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Namespace.get(kubeconfig, "unreachable-ns")
    end
  end

  describe "create/3" do
    test "creates namespace with standard labels", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :apply, fn _req, manifest ->
        assert manifest["apiVersion"] == "v1"
        assert manifest["kind"] == "Namespace"
        assert manifest["metadata"]["name"] == "new-ns"
        assert manifest["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"

        {:ok, %{status: 201, body: Map.put(manifest, "status", %{"phase" => "Active"})}}
      end)

      assert {:ok, created} = Namespace.create(kubeconfig, "new-ns", %{})
      assert created["metadata"]["name"] == "new-ns"
    end

    test "creates namespace with custom labels", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :apply, fn _req, manifest ->
        assert manifest["metadata"]["labels"]["custom"] == "label"
        assert manifest["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"

        {:ok, %{status: 201, body: manifest}}
      end)

      assert {:ok, _result} =
               Namespace.create(kubeconfig, "labeled-ns", %{labels: %{"custom" => "label"}})
    end

    test "returns ok when namespace already exists (200)", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :apply, fn _req, _manifest ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-ns"}}}}
      end)

      assert {:ok, _result} = Namespace.create(kubeconfig, "existing-ns", %{})
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :apply, fn _req, _manifest ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      assert {:error, %Error{reason: :forbidden}} =
               Namespace.create(kubeconfig, "forbidden-ns", %{})
    end
  end

  describe "delete/2" do
    test "deletes namespace successfully", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :delete, fn _req, "delete-ns" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = Namespace.delete(kubeconfig, "delete-ns")
    end

    test "returns ok when deletion is initiated (202)", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :delete, fn _req, "terminating-ns" ->
        {:ok, %{status: 202}}
      end)

      assert :ok = Namespace.delete(kubeconfig, "terminating-ns")
    end

    test "returns not_found error for missing namespace", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :delete, fn _req, "missing-ns" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} = Namespace.delete(kubeconfig, "missing-ns")
    end
  end

  describe "exists?/2" do
    test "returns true when namespace exists", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "existing-ns" ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-ns"}}}}
      end)

      assert Namespace.exists?(kubeconfig, "existing-ns") == true
    end

    test "returns false when namespace not found", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "missing-ns" ->
        {:ok, %{status: 404, body: %{}}}
      end)

      assert Namespace.exists?(kubeconfig, "missing-ns") == false
    end

    test "returns false on connection errors", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "error-ns" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert Namespace.exists?(kubeconfig, "error-ns") == false
    end

    test "returns false on other errors", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "error-ns" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert Namespace.exists?(kubeconfig, "error-ns") == false
    end
  end

  describe "status/2" do
    test "returns phase when namespace exists", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "active-ns" ->
        {:ok,
         %{
           status: 200,
           body: %{"metadata" => %{"name" => "active-ns"}, "status" => %{"phase" => "Active"}}
         }}
      end)

      assert {:ok, "Active"} = Namespace.status(kubeconfig, "active-ns")
    end

    test "returns nil when phase not available", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "no-phase-ns" ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "no-phase-ns"}}}}
      end)

      assert {:ok, nil} = Namespace.status(kubeconfig, "no-phase-ns")
    end

    test "returns error when namespace not found", %{kubeconfig: kubeconfig} do
      expect(Kubereq, :get, fn _req, "missing-ns" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} = Namespace.status(kubeconfig, "missing-ns")
    end
  end

  # Integration tests - these require a real cluster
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
