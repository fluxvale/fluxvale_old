defmodule FluxVale.Clients.K8s.Resources.Node do
  @moduledoc """
  Read operations for Kubernetes Nodes.

  Used by cluster health checks to query node status and aggregate
  allocatable CPU and memory capacity across all nodes.

  ## Capacity units

  - CPU: returned as `Decimal` cores (e.g., "4" → 4.0, "500m" → 0.5)
  - Memory: returned as integer MiB (mebibytes, 1024-based)
    (e.g., "8192Mi" → 8192, "8Gi" → 8192, "1024Ki" → 1)
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @typedoc "Aggregated cluster capacity"
  @type capacity :: %{
          cpu: Decimal.t(),
          memory: non_neg_integer()
        }

  @doc """
  Lists all nodes in the cluster.

  Returns `{:ok, nodes}` where nodes is a list of node manifests,
  or `{:error, %Error{}}` on failure.
  """
  @spec list(Kubereq.Kubeconfig.t()) :: {:ok, list(map())} | {:error, Error.t()}
  def list(kubeconfig) do
    req = create_req(kubeconfig)

    case Kubereq.list(req) do
      {:ok, %{status: 200, body: %{"items" => items}}} ->
        {:ok, items}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets a specific node by name.

  Returns `{:ok, node}` on success, `{:error, %Error{reason: :not_found}}`
  if the node doesn't exist.
  """
  @spec get(Kubereq.Kubeconfig.t(), String.t()) :: {:ok, map()} | {:error, Error.t()}
  def get(kubeconfig, name) do
    req = create_req(kubeconfig)

    case Kubereq.get(req, name) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Aggregates allocatable CPU and memory across all nodes.

  Returns `{:ok, %{cpu: decimal_cores, memory: mib}}` on success,
  or `{:error, %Error{}}` on failure.

  An empty cluster (no nodes) returns `{:ok, %{cpu: 0, memory: 0}}`.
  """
  @spec capacity(Kubereq.Kubeconfig.t()) :: {:ok, capacity()} | {:error, Error.t()}
  def capacity(kubeconfig) do
    case list(kubeconfig) do
      {:ok, nodes} ->
        total_cpu =
          nodes
          |> Enum.map(&parse_cpu(get_in(&1, ["status", "allocatable", "cpu"])))
          |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

        total_memory =
          nodes
          |> Enum.map(&parse_memory(get_in(&1, ["status", "allocatable", "memory"])))
          |> Enum.sum()

        Logger.debug("Cluster capacity: #{total_cpu} CPU cores, #{total_memory} MiB memory")

        {:ok, %{cpu: total_cpu, memory: total_memory}}

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Parses a Kubernetes CPU quantity string to Decimal cores.

  - `"4"` → `Decimal.new("4")` (4 cores)
  - `"500m"` → `Decimal.new("0.5")` (500 millicores = 0.5 cores)
  - `"1500m"` → `Decimal.new("1.5")` (1.5 cores)
  """
  @spec parse_cpu(String.t() | nil) :: Decimal.t()
  def parse_cpu(nil), do: Decimal.new(0)

  def parse_cpu(string) when is_binary(string) do
    if String.ends_with?(string, "m") do
      string
      |> String.trim_trailing("m")
      |> Decimal.new()
      |> Decimal.div(Decimal.new(1000))
    else
      Decimal.new(string)
    end
  end

  @doc """
  Parses a Kubernetes memory quantity string to integer MiB.

  - `"8192Mi"` → `8192` (mebibytes)
  - `"8Gi"` → `8192` (gibibytes → mebibytes)
  - `"1024Ki"` → `1` (kibibytes → mebibytes)
  - `"1Ti"` → `1_048_576` (tebibytes → mebibytes)

  Sub-MiB values are truncated via integer division — e.g. 512Ki → 0 MiB.
  This matches the integer MiB return type. Use `Decimal` if sub-MiB
  precision is needed in the future.

  Bare numbers without suffix are treated as MiB. In practice, K8s node
  allocatable always uses suffixed notation, so this fallback is purely
  defensive.
  """
  @spec parse_memory(String.t() | nil) :: non_neg_integer()
  def parse_memory(nil), do: 0

  def parse_memory(string) when is_binary(string) do
    cond do
      String.ends_with?(string, "Ki") ->
        string
        |> String.trim_trailing("Ki")
        |> parse_integer()
        |> div(1024)

      String.ends_with?(string, "Mi") ->
        string
        |> String.trim_trailing("Mi")
        |> parse_integer()

      String.ends_with?(string, "Gi") ->
        string
        |> String.trim_trailing("Gi")
        |> parse_integer()
        |> Kernel.*(1024)

      String.ends_with?(string, "Ti") ->
        string
        |> String.trim_trailing("Ti")
        |> parse_integer()
        |> Kernel.*(1024 * 1024)

      String.ends_with?(string, "Pi") ->
        string
        |> String.trim_trailing("Pi")
        |> parse_integer()
        |> Kernel.*(1024 * 1024 * 1024)

      String.ends_with?(string, "Ei") ->
        string
        |> String.trim_trailing("Ei")
        |> parse_integer()
        |> Kernel.*(1024 * 1024 * 1024 * 1024)

      true ->
        parse_integer(string)
    end
  end

  defp parse_integer(string) do
    case Integer.parse(string) do
      {value, _rest} -> value
      :error -> 0
    end
  end

  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(), kubeconfig: kubeconfig, api_version: "v1", kind: "Node")
  end
end
