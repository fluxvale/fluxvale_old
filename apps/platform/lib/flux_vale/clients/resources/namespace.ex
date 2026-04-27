defmodule FluxVale.Clients.K8s.Resources.Namespace do
  @moduledoc """
  CRUD operations for Kubernetes Namespaces.

  Namespaces provide isolation boundaries for customer apps. Each customer app
  gets its own namespace (e.g., `app-<uuid>`).

  Standard labels applied to all namespaces created by FluxVale:
  - `app.kubernetes.io/managed-by: fluxvale`
  - `fluxvale.io/app-id: <uuid>`
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @typedoc "Simplified namespace specification"
  @type spec :: %{
          optional(:labels) => map()
        }

  @doc """
  Lists all namespaces in the cluster.

  Returns `{:ok, namespaces}` where namespaces is a list of namespace manifests,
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
  Gets a specific namespace by name.

  Returns `{:ok, namespace}` on success, `{:error, %Error{reason: :not_found}}`
  if the namespace doesn't exist.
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
  Creates a namespace with the given name and optional labels.

  Standard FluxVale labels are automatically applied:
  - `app.kubernetes.io/managed-by: fluxvale`

  Additional labels can be passed in the `spec[:labels]` map.

  Returns `{:ok, namespace}` on success, `{:error, %Error{reason: :already_exists}}`
  if the namespace already exists.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), spec()) :: {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, name, spec \\ %{}) do
    req = create_req(kubeconfig)

    labels =
      Map.merge(
        %{"app.kubernetes.io/managed-by" => "fluxvale"},
        spec[:labels] || %{}
      )

    manifest = %{
      "apiVersion" => "v1",
      "kind" => "Namespace",
      "metadata" => %{
        "name" => name,
        "labels" => labels
      }
    }

    case Kubereq.apply(req, manifest, "fluxvale") do
      {:ok, %{status: 201, body: body}} ->
        Logger.debug("Created namespace: #{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        Logger.debug("Namespace already exists: #{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Deletes a namespace by name.

  **Warning**: This deletes all resources within the namespace.

  Returns `:ok` on success, `{:error, %Error{reason: :not_found}}` if the
  namespace doesn't exist.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, name) do
    req = create_req(kubeconfig)

    case Kubereq.delete(req, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted namespace: #{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("Namespace deletion initiated: #{name}")
        :ok

      {:ok, %{status: 404}} ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Checks if a namespace exists.

  Returns `{:ok, boolean()}` on success, `{:error, %Error{}}` on API errors.
  """
  @spec exists?(Kubereq.Kubeconfig.t(), String.t()) ::
          {:ok, boolean()} | {:error, Error.t()}
  def exists?(kubeconfig, name) do
    case get(kubeconfig, name) do
      {:ok, _namespace} -> {:ok, true}
      {:error, %Error{reason: :not_found}} -> {:ok, false}
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Gets the status phase of a namespace.

  Returns `{:ok, phase}` where phase is one of:
  - `"Active"` - Namespace is active
  - `"Terminating"` - Namespace is being deleted
  - `nil` - Phase not available

  Or `{:error, %Error{}}` on failure.
  """
  @spec status(Kubereq.Kubeconfig.t(), String.t()) ::
          {:ok, String.t() | nil} | {:error, Error.t()}
  def status(kubeconfig, name) do
    case get(kubeconfig, name) do
      {:ok, namespace} ->
        phase = get_in(namespace, ["status", "phase"])
        {:ok, phase}

      {:error, error} ->
        {:error, error}
    end
  end

  # Private helper to create a Req request with Kubereq attached
  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(), kubeconfig: kubeconfig, api_version: "v1", kind: "Namespace")
  end
end
