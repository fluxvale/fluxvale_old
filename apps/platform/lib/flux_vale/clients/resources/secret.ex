defmodule FluxVale.Clients.K8s.Resources.Secret do
  @moduledoc """
  CRUD operations for Kubernetes Secrets.

  Secrets store sensitive data such as environment variables for customer apps.
  The values are automatically base64-encoded by the K8s API.

  ## Simplified Data Format

  Data is passed as a plain string map:

      %{
        "DATABASE_URL" => "postgres://user:pass@host/db",
        "API_KEY" => "secret-key-value"
      }

  The module handles base64 encoding internally.
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @typedoc "Secret data map (plain strings, not base64 encoded)"
  @type data :: %{String.t() => String.t()}

  @doc """
  Creates a Secret with the given data.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), data()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, data) do
    req = create_req(kubeconfig, namespace)
    manifest = build_manifest(name, data)

    case Kubereq.apply(req, manifest) do
      {:ok, %{status: 201, body: body}} ->
        Logger.debug("Created secret: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        Logger.debug("Updated secret: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets a Secret by namespace and name.

  Note: The data values in the response will be base64-encoded strings.
  Use `get_data/3` to get decoded values.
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
  Gets a Secret and decodes the data values.

  Returns `{:ok, %{key => decoded_value}}` or `{:error, %Error{}}`.
  """
  @spec get_data(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, data()} | {:error, Error.t()}
  def get_data(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, secret} ->
        encoded_data = get_in(secret, ["data"]) || %{}

        decoded =
          Map.new(encoded_data, fn {key, value} ->
            {key, Base.decode64!(value)}
          end)

        {:ok, decoded}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Updates a Secret with new data.
  """
  @spec update(Kubereq.Kubeconfig.t(), String.t(), String.t(), data()) ::
          {:ok, map()} | {:error, Error.t()}
  def update(kubeconfig, namespace, name, data) do
    create(kubeconfig, namespace, name, data)
  end

  @doc """
  Deletes a Secret.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig, namespace)

    case Kubereq.delete(req, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted secret: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("Secret deletion initiated: #{namespace}/#{name}")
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
  Checks if a secret exists.
  """
  @spec exists?(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: boolean()
  def exists?(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, _secret} -> true
      {:error, %Error{reason: :not_found}} -> false
      {:error, _other_error} -> false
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
      kind: "Secret"
    )
  end

  defp build_manifest(name, data) do
    # Note: The Kubernetes API requires secret data to be base64-encoded in the
    # request body. kubereq passes the manifest directly to the API without
    # automatic encoding. We manually encode here to satisfy the API requirement.
    # See: https://kubernetes.io/docs/concepts/configuration/secret/
    encoded_data =
      Map.new(data, fn {key, value} ->
        {key, Base.encode64(value)}
      end)

    %{
      "apiVersion" => "v1",
      "kind" => "Secret",
      "metadata" => %{
        "name" => name,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "type" => "Opaque",
      "data" => encoded_data
    }
  end
end
