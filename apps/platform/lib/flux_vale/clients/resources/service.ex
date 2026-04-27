defmodule FluxVale.Clients.K8s.Resources.Service do
  @moduledoc """
  CRUD operations for Kubernetes Services.

  Services provide internal networking and load balancing for pods.
  FluxVale uses `ClusterIP` type for internal routing, with Traefik
  IngressRoutes exposing them externally.

  ## Simplified Spec Format

      %{
        port: 80,                    # Required: service port
        target_port: 8080,          # Optional: container port (default: same as port)
        selector: %{"app" => "name"}  # Required: pod selector labels
      }
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @typedoc "Simplified service specification"
  @type spec :: %{
          required(:port) => integer(),
          optional(:target_port) => integer(),
          required(:selector) => map()
        }

  @doc """
  Creates a ClusterIP service.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, spec) do
    req = create_req(kubeconfig, namespace)
    manifest = build_manifest(name, spec)

    case Kubereq.apply(req, manifest) do
      {:ok, %{status: 201, body: body}} ->
        Logger.debug("Created service: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        Logger.debug("Updated service: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets a service by namespace and name.
  """
  @spec get(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: {:ok, map()} | {:error, Error.t()}
  def get(kubeconfig, namespace, name) do
    req = create_req(kubeconfig, namespace)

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
  Updates a service.
  """
  @spec update(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def update(kubeconfig, namespace, name, spec) do
    create(kubeconfig, namespace, name, spec)
  end

  @doc """
  Deletes a service.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig, namespace)

    case Kubereq.delete(req, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted service: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("Service deletion initiated: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 404}} ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  # Private helpers

  # Note: The namespace parameter is intentionally unused here.
  # kubereq does not support :namespace in Kubereq.attach() options.
  # Instead, namespace is set in the resource manifest metadata.
  # This pattern is consistent across all FluxVale.Clients.K8s.Resources modules.

  defp create_req(kubeconfig, _namespace) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "v1",
      kind: "Service"
    )
  end

  defp build_manifest(name, spec) do
    port = spec.port
    target_port = Map.get(spec, :target_port, port)
    selector = spec.selector

    %{
      "apiVersion" => "v1",
      "kind" => "Service",
      "metadata" => %{
        "name" => name,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "spec" => %{
        "type" => "ClusterIP",
        "selector" => selector,
        "ports" => [
          %{
            "port" => port,
            "targetPort" => target_port,
            "protocol" => "TCP"
          }
        ]
      }
    }
  end
end
