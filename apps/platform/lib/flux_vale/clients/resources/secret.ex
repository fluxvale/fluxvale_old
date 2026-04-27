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
    req = create_req(kubeconfig)
    manifest = build_manifest(namespace, name, data)

    case Kubereq.apply(req, manifest, "fluxvale") do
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
    req = create_req(kubeconfig)

    case Kubereq.get(req, namespace, name) do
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
        decode_secret_data(encoded_data)

      {:error, error} ->
        {:error, error}
    end
  end

  # Decodes base64-encoded secret data, returning error on invalid encoding.
  defp decode_secret_data(encoded_data) do
    Enum.reduce_while(encoded_data, {:ok, %{}}, fn {key, value}, {:ok, acc} ->
      decode_single_key(key, value, acc)
    end)
  end

  defp decode_single_key(key, value, acc) do
    case Base.decode64(value) do
      {:ok, decoded} ->
        {:cont, {:ok, Map.put(acc, key, decoded)}}

      :error ->
        {:halt, {:error, Error.validation_error("Invalid base64 encoding for key: #{key}")}}
    end
  end

  @doc """
  Upserts a Secret with new data.

  Creates the secret if it doesn't exist, updates it if it does.
  This is a Server-Side Apply operation.
  """
  @spec upsert(Kubereq.Kubeconfig.t(), String.t(), String.t(), data()) ::
          {:ok, map()} | {:error, Error.t()}
  def upsert(kubeconfig, namespace, name, data) do
    create(kubeconfig, namespace, name, data)
  end

  @doc """
  Deletes a Secret.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig)

    case Kubereq.delete(req, namespace, name) do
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

  Returns `{:ok, boolean()}` on success, `{:error, %Error{}}` on API errors.
  """
  @spec exists?(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, boolean()} | {:error, Error.t()}
  def exists?(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, _secret} -> {:ok, true}
      {:error, %Error{reason: :not_found}} -> {:ok, false}
      {:error, error} -> {:error, error}
    end
  end

  # Private helpers

  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "v1",
      kind: "Secret"
    )
  end

  defp build_manifest(namespace, name, data) do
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
        "namespace" => namespace,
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
