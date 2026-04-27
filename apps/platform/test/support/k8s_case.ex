defmodule FluxVale.Clients.K8sCase do
  @moduledoc """
  Shared ExUnit case template for Kubernetes resource tests.

  Provides two modes:
  - Unit tests: Mock K8s API responses via Mimic (default)
  - Integration tests: Real kind cluster (tagged @tag :k8s_integration)

  ## Usage

      use FluxVale.Clients.K8sCase

      test "creates a namespace" do
        # Unit test - mocked by default
        {:ok, result} = K8s.Resources.Namespace.create(conn, "test-ns")
        assert result["metadata"]["name"] == "test-ns"
      end

      @tag :k8s_integration
      test "creates a namespace on real cluster", %{conn: conn, namespace: ns} do
        # Integration test - uses real cluster
        {:ok, result} = K8s.Resources.Namespace.create(conn, ns)
        assert result["metadata"]["name"] == ns
      end
  """
  use ExUnit.CaseTemplate

  alias FluxVale.Clients.K8s.Error
  alias Kubereq.Kubeconfig
  # Dialyzer suppressions for kubereq typespec mismatches
  @dialyzer [{:nowarn_function, setup_integration_test: 1}]

  using do
    quote do
      import FluxVale.Clients.K8sCase

      alias FluxVale.Clients.K8s
    end
  end

  setup tags do
    if tags[:k8s_integration] do
      setup_integration_test(tags)
    else
      setup_unit_test(tags)
    end
  end

  # Unit test setup - mocks Kubereq
  defp setup_unit_test(_tags) do
    # Verify K8s is disabled in test env
    config = Application.get_env(:flux_vale, :k8s, [])

    if config[:enabled] != false do
      raise "K8s must be disabled (enabled: false) in test.exs for unit tests"
    end

    # Return a mock connection that tests can use
    {:ok, %{mock_conn: :mock}}
  end

  # Integration test setup - connects to real kind cluster
  defp setup_integration_test(_tags) do
    # Check if KUBECONFIG_PATH is set for integration tests
    kubeconfig_path = System.get_env("KUBECONFIG_PATH")

    if !kubeconfig_path do
      raise "K8s integration tests require KUBECONFIG_PATH environment variable to be set"
    end

    if !File.exists?(kubeconfig_path) do
      raise "K8s integration tests: KUBECONFIG_PATH points to non-existent file: #{kubeconfig_path}"
    end

    # Load kubeconfig directly (bypassing Client GenServer which is disabled in test)
    kubeconfig =
      Kubeconfig.load([
        {Kubeconfig.File, path: kubeconfig_path},
        Kubeconfig.CurrentContext
      ])

    if is_nil(kubeconfig.current_context) || kubeconfig.clusters == [] do
      raise "K8s integration tests: Failed to load kubeconfig from #{kubeconfig_path}"
    end

    # Generate unique test namespace using crypto-secure random (like client)
    random_suffix =
      8
      |> :crypto.strong_rand_bytes()
      |> Base.encode16(case: :lower)

    test_ns = "test-#{random_suffix}-#{System.monotonic_time(:millisecond)}"

    # Create test namespace
    req = Kubereq.attach(Req.new(), kubeconfig: kubeconfig, api_version: "v1", kind: "Namespace")

    namespace_manifest = %{
      "apiVersion" => "v1",
      "kind" => "Namespace",
      "metadata" => %{
        "name" => test_ns,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale-test",
          "fluxvale.io/test-id" => test_ns
        }
      }
    }

    # Create namespace (ignore if already exists)
    case Kubereq.apply(req, namespace_manifest) do
      {:ok, %{status: 201}} -> :ok
      {:ok, %{status: 200}} -> :ok
      {:error, error} -> raise "Failed to create test namespace: #{inspect(error)}"
    end

    on_exit(fn ->
      # Cleanup: delete test namespace
      case Kubereq.delete(req, test_ns) do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end)

    {:ok, %{conn: kubeconfig, namespace: test_ns}}
  end

  @doc """
  Creates a mock K8s API response for use in unit tests.
  """
  def mock_k8s_response(resource_kind, name, namespace \\ nil, overrides \\ %{}) do
    base = %{
      "apiVersion" => api_version(resource_kind),
      "kind" => resource_kind,
      "metadata" => %{
        "name" => name,
        "namespace" => namespace,
        "uid" => "mock-uid-#{:rand.uniform(999_999)}",
        "resourceVersion" => "1",
        "creationTimestamp" => DateTime.to_iso8601(DateTime.utc_now())
      }
    }

    deep_merge(base, overrides)
  end

  @doc """
  Creates an error response for K8s API errors.
  """
  def mock_k8s_error(status_code, reason, message) do
    %Error{
      status_code: status_code,
      reason: reason,
      message: message,
      details: %{"message" => message, "status" => to_string(status_code)}
    }
  end

  # Helper functions

  defp api_version("Namespace"), do: "v1"
  defp api_version("Secret"), do: "v1"
  defp api_version("Service"), do: "v1"
  defp api_version("PersistentVolumeClaim"), do: "v1"
  defp api_version("Deployment"), do: "apps/v1"
  defp api_version("IngressRoute"), do: "traefik.io/v1alpha1"
  defp api_version(_), do: "v1"

  @doc """
  Helper for polling assertions in async tests.

  Retries the given function until it returns a truthy value or the max
  retries is reached. Useful for testing eventually consistent state.

  ## Examples

      eventually(fn ->
        case Namespace.get(conn, "test-ns") do
          {:error, %{reason: :not_found}} -> true
          _ -> false
        end
      end)

  """
  def eventually(fun, retries \\ 30, delay_ms \\ 100) do
    case fun.() do
      true ->
        :ok

      false when retries > 0 ->
        Process.sleep(delay_ms)
        eventually(fun, retries - 1, delay_ms)

      false ->
        flunk("eventually/3 timeout: condition was not met after all retries")
    end
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _key, left_val, right_val ->
      deep_merge(left_val, right_val)
    end)
  end

  defp deep_merge(_left, right), do: right
end
