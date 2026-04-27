defmodule FluxVale.Clients.K8s.Client do
  @moduledoc """
  GenServer that manages the Kubernetes connection.

  Started under the application supervision tree. Loads kubeconfig once at
  startup and provides cached connections for K8s resource operations.

  ## Configuration

  In `config/dev.exs`:
      config :flux_vale, :k8s,
        kubeconfig_path: "../../.kube/fluxvale-dev-kubeconfig.yaml",
        cluster_name: "fluxvale-dev"

  In `config/test.exs`:
      config :flux_vale, :k8s,
        enabled: false

  In `config/runtime.exs` (production):
      config :flux_vale, :k8s,
        kubeconfig_path: System.get_env("KUBECONFIG_PATH"),
        kubeconfig_base64: System.get_env("KUBECONFIG_BASE64"),
        cluster_name: System.get_env("K8S_CLUSTER_NAME")

  ## Usage

      # Get the cached kubeconfig (for use with Kubereq)
      {:ok, kubeconfig} = FluxVale.Clients.K8s.Client.kubeconfig()

      # Check if K8s is enabled
      FluxVale.Clients.K8s.Client.enabled?()
  """
  # Dialyzer suppressions for kubereq typespec mismatches and pattern match warnings
  # Kubeconfig.load/1 accepts a list of pipeline steps but typespec says single step
  use GenServer

  alias FluxVale.Clients.K8s.Error
  alias Kubereq.Kubeconfig

  require Logger

  @dialyzer [
    {:nowarn_function, load_from_file: 1},
    {:nowarn_function, load_in_cluster: 0},
    {:nowarn_function, init: 1},
    {:nowarn_function, handle_call: 3}
  ]

  @type t :: %__MODULE__{
          kubeconfig: Kubeconfig.t() | nil,
          enabled: boolean()
        }

  defstruct [:kubeconfig, :enabled]

  # Client API

  @doc """
  Starts the K8s Client GenServer.

  Returns `:ignore` in test environment when `enabled: false`.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    config = Application.get_env(:flux_vale, :k8s, [])

    if config[:enabled] == false do
      :ignore
    else
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end
  end

  @doc """
  Returns the cached kubeconfig for use with Kubereq.

  Returns `{:ok, kubeconfig}` or `{:error, reason}`.
  """
  @spec kubeconfig() :: {:ok, Kubeconfig.t()} | {:error, Error.t()}
  def kubeconfig do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error,
         %Error{
           reason: :connection_error,
           message: "K8s client not running (disabled in this environment)",
           status_code: nil,
           details: nil
         }}

      _pid ->
        GenServer.call(__MODULE__, :kubeconfig)
    end
  end

  @doc """
  Checks if the K8s client is enabled.
  """
  @spec enabled?() :: boolean()
  def enabled? do
    case Process.whereis(__MODULE__) do
      nil ->
        config = Application.get_env(:flux_vale, :k8s, [])
        config[:enabled] != false

      _pid ->
        GenServer.call(__MODULE__, :enabled)
    end
  end

  @doc """
  Checks if a connection to the K8s cluster is established.
  """
  @spec connected?() :: boolean()
  def connected? do
    case Process.whereis(__MODULE__) do
      nil ->
        false

      _pid ->
        case GenServer.call(__MODULE__, :kubeconfig) do
          {:ok, _kubeconfig} -> true
          {:error, _reason} -> false
        end
    end
  end

  @doc """
  Reloads the kubeconfig from configuration.
  """
  @spec reload() :: :ok | {:error, Error.t()}
  def reload do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error,
         %Error{
           reason: :connection_error,
           message: "K8s client not running (disabled in this environment)",
           status_code: nil,
           details: nil
         }}

      _pid ->
        GenServer.call(__MODULE__, :reload)
    end
  end

  # Server Callbacks

  @impl GenServer
  def init(_opts) do
    config = Application.get_env(:flux_vale, :k8s, [])

    case load_kubeconfig(config) do
      {:ok, kubeconfig} ->
        Logger.info("K8s Client connected to cluster: #{kubeconfig.current_context}")
        {:ok, %__MODULE__{kubeconfig: kubeconfig, enabled: true}}

      {:error, reason} ->
        Logger.warning("K8s Client failed to connect: #{inspect(reason)}")
        # Don't crash the supervisor - return error state
        {:ok, %__MODULE__{kubeconfig: nil, enabled: true}}
    end
  end

  @impl GenServer
  def handle_call(:kubeconfig, _from, state) do
    if state.kubeconfig do
      {:reply, {:ok, state.kubeconfig}, state}
    else
      error = %Error{
        reason: :connection_error,
        message: "K8s client not connected",
        status_code: nil,
        details: nil
      }

      {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call(:enabled, _from, state) do
    {:reply, state.enabled, state}
  end

  @impl GenServer
  def handle_call(:reload, _from, state) do
    config = Application.get_env(:flux_vale, :k8s, [])

    case load_kubeconfig(config) do
      {:ok, kubeconfig} ->
        Logger.info("K8s Client reloaded: #{kubeconfig.current_context}")
        {:reply, :ok, %{state | kubeconfig: kubeconfig}}

      {:error, error} ->
        {:reply, {:error, error}, %{state | kubeconfig: nil}}
    end
  end

  # Helper functions

  defp load_kubeconfig(config) do
    cond do
      # File-based kubeconfig (dev or prod with file path)
      config[:kubeconfig_path] && File.exists?(config[:kubeconfig_path]) ->
        load_from_file(config[:kubeconfig_path])

      # Base64-encoded kubeconfig (prod with env var)
      config[:kubeconfig_base64] ->
        load_from_base64(config[:kubeconfig_base64])

      # In-cluster config (running inside K8s pod)
      config[:in_cluster] == true || in_cluster?() ->
        load_in_cluster()

      true ->
        {:error,
         %Error{
           reason: :connection_error,
           message: "No kubeconfig configured. Set KUBECONFIG_PATH or KUBECONFIG_BASE64.",
           status_code: nil,
           details: nil
         }}
    end
  end

  defp load_from_file(path) do
    kubeconfig =
      Kubeconfig.load([
        {Kubeconfig.File, path: path},
        Kubeconfig.CurrentContext
      ])

    # Note: kubereq returns halted: true even on successful kubeconfig load
    # -- this is normal behavior for the pipeline architecture.
    # We check for valid data instead of relying solely on the halted flag.
    if is_nil(kubeconfig.current_context) || kubeconfig.clusters == [] do
      {:error,
       %Error{
         reason: :connection_error,
         message: "Failed to load kubeconfig from #{path}",
         status_code: nil,
         details: nil
       }}
    else
      {:ok, kubeconfig}
    end
  rescue
    e ->
      {:error,
       %Error{
         reason: :connection_error,
         message: "Exception loading kubeconfig: #{Exception.message(e)}",
         status_code: nil,
         details: nil
       }}
  end

  defp load_from_base64(base64_string) do
    decoded = Base.decode64!(base64_string)

    # Use cryptographically secure random bytes for temp filename
    # and set restrictive permissions (0o600) for kubeconfig security
    temp_path =
      Path.join(System.tmp_dir!(), "fluxvale-kubeconfig-#{generate_secure_random()}")

    File.write!(temp_path, decoded)
    File.chmod!(temp_path, 0o600)

    try do
      load_from_file(temp_path)
    after
      # Ensure temp file is always cleaned up, even if load_from_file crashes
      File.rm(temp_path)
    end
  rescue
    e ->
      {:error,
       %Error{
         reason: :connection_error,
         message: "Failed to decode base64 kubeconfig: #{Exception.message(e)}",
         status_code: nil,
         details: nil
       }}
  end

  defp generate_secure_random do
    # Generate 16 random bytes and encode as hex for secure filename
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end

  defp load_in_cluster do
    kubeconfig = Kubeconfig.load([Kubeconfig.InCluster])

    if kubeconfig.halted do
      {:error,
       %Error{
         reason: :connection_error,
         message: "Failed to load in-cluster kubeconfig",
         status_code: nil,
         details: nil
       }}
    else
      {:ok, kubeconfig}
    end
  rescue
    e ->
      {:error,
       %Error{
         reason: :connection_error,
         message: "Exception loading in-cluster kubeconfig: #{Exception.message(e)}",
         status_code: nil,
         details: nil
       }}
  end

  defp in_cluster? do
    # Check if running inside a Kubernetes pod
    File.exists?("/var/run/secrets/kubernetes.io/serviceaccount/token")
  end
end
