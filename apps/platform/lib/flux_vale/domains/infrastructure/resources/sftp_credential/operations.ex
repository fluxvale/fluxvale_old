defmodule FluxVale.Infrastructure.SftpCredentialOperations do
  @moduledoc """
  Operations for the SFTP credential lifecycle.

  All provisioning, rotation, deprovisioning, and credential storage logic
  lives here — the SftpCredential resource stays a clean Ash DSL declaration.
  Operations run with `authorize?: false` for internal K8s/SFTPGo calls.
  """

  alias Ash.Error.Changes.InvalidAttribute
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.SftpGo
  alias FluxVale.Infrastructure.Pod
  alias FluxVale.Infrastructure.SftpCredential

  require Logger

  @sftp_cred_secret "app-sftp-creds"

  ## Public operations (called from the resource's change fn blocks)

  @doc """
  Provisions a new SFTP gateway user + K8s credential Secret for a pod.
  Returns `{:ok, %{sftpgo_user_id: id, password: pw}}` or `{:error, error}`.
  """
  @spec provision(Pod.t()) ::
          {:ok, %{sftpgo_user_id: pos_integer(), password: String.t()}} | {:error, term()}
  def provision(pod) do
    pod_id = to_string(pod.id)
    gateway_password = generate_password()
    sidecar_password = generate_password()
    client = SftpGo.new()
    payload = SftpGo.build_gateway_user(pod_id, gateway_password, sidecar_password)

    with {:ok, kubeconfig} <- resolve_kubeconfig(),
         {:ok, %{"id" => user_id}} <- SftpGo.create_user(client, payload),
         {:ok, _secret} <-
           write_cred_secret(
             kubeconfig,
             pod.namespace,
             pod_id,
             user_id,
             gateway_password,
             sidecar_password
           ) do
      {:ok, %{sftpgo_user_id: user_id, password: gateway_password}}
    else
      {:error, %Error{}} ->
        Logger.warning(
          "SFTP gateway user '#{payload["username"]}' may be orphaned for pod #{pod.id} " <>
            "after cred Secret write failed; cleaned up at pod destroy"
        )

        {:error, "failed to store SFTP credentials in K8s Secret"}

      {:error, _error} = error ->
        error
    end
  end

  @doc """
  Rotates the SFTP password for an existing credential.
  Returns `{:ok, %{hostname, username, password}}` or `{:error, error}`.
  """
  @spec rotate_password(SftpCredential.t()) ::
          {:ok, map()} | {:error, term()}
  def rotate_password(credential) do
    new_password = generate_password()
    client = SftpGo.new()

    with {:ok, pod} <- Pod.get_by_id(credential.pod_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig(),
         {:ok, creds_data} <- Secret.get_data(kubeconfig, pod.namespace, @sftp_cred_secret),
         sidecar_password = creds_data["SFTPGO_SIDECAR_PASSWORD"],
         payload = SftpGo.build_gateway_user(pod.id, new_password, sidecar_password),
         {:ok, _user} <- SftpGo.update_user(client, credential.sftpgo_user_id, payload),
         {:ok, _secret} <-
           write_cred_secret(
             kubeconfig,
             pod.namespace,
             to_string(pod.id),
             credential.sftpgo_user_id,
             new_password,
             sidecar_password
           ) do
      {:ok,
       %{
         hostname: gateway_host(),
         username: SftpGo.gateway_username(pod.id),
         password: new_password
       }}
    end
  end

  @doc """
  Deprovisions the SFTP gateway user + K8s credential Secret.
  Returns `:ok` or `{:error, error}`.
  """
  @spec deprovision(SftpCredential.t()) :: :ok | {:error, term()}
  def deprovision(credential) do
    client = SftpGo.new()

    with {:ok, pod} <- Pod.get_by_id(credential.pod_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig(),
         :ok <- SftpGo.delete_user(client, credential.sftpgo_user_id) do
      safe_delete_secret(kubeconfig, pod.namespace)
    end
  end

  @doc """
  Flips the Pod's denormalized `sftp_enabled` flag.
  """
  @spec flip_pod_sftp_enabled(String.t(), boolean()) :: {:ok, map()} | {:error, term()}
  def flip_pod_sftp_enabled(pod_id, enabled) do
    Logger.warning("Flipping sftp_enabled=#{enabled} for pod #{pod_id}")

    pod = Pod.get_by_id!(pod_id, authorize?: false)

    pod
    |> Ash.Changeset.for_update(:update, %{}, authorize?: false)
    |> Ash.Changeset.force_change_attribute(:sftp_enabled, enabled)
    |> Ash.update()
  end

  @doc """
  Fetches the Pod for a given pod_id (used by the enable action).
  """
  @spec fetch_pod(String.t()) :: Pod.t()
  def fetch_pod(pod_id) do
    Pod.get_by_id!(pod_id, authorize?: false)
  end

  @doc """
  Builds the credential metadata map returned on enable/rotate.
  """
  @spec credential_metadata(String.t(), String.t()) :: map()
  def credential_metadata(pod_id, password) do
    %{
      hostname: gateway_host(),
      username: SftpGo.gateway_username(pod_id),
      password: password
    }
  end

  @doc """
  Converts any external error into a proper Ash InvalidAttribute error
  so AshJsonApi serializes it as a 400 instead of crashing with 500.
  """
  @spec to_ash_error(term()) :: struct()
  def to_ash_error(error) do
    InvalidAttribute.exception(
      field: :sftpgo_user_id,
      message: format_error(error)
    )
  end

  @doc """
  Extracts a human-readable message from any error type.
  """
  @spec format_error(term()) :: String.t()
  def format_error(%{message: message}) when is_binary(message), do: message
  def format_error(message) when is_binary(message), do: message

  # coveralls-ignore-start - defensive: all known errors have a :message field or are strings
  def format_error(other), do: "SFTP operation failed: #{inspect(other)}"
  # coveralls-ignore-stop

  @doc """
  The public SFTP gateway hostname users enter in FileZilla/rclone.
  """
  @spec gateway_host() :: String.t()
  def gateway_host do
    Application.get_env(:flux_vale, :sftp_go, [])[:gateway_host] || "localhost"
  end

  ## Internal helpers

  defp write_cred_secret(kubeconfig, namespace, pod_id, user_id, gateway_password, sidecar_password) do
    Secret.create(kubeconfig, namespace, @sftp_cred_secret, %{
      "SFTP_USERNAME" => SftpGo.gateway_username(pod_id),
      "SFTP_PASSWORD" => gateway_password,
      "SFTPGO_USER_ID" => to_string(user_id),
      "SFTPGO_SIDECAR_PASSWORD" => sidecar_password
    })
  end

  defp safe_delete_secret(kubeconfig, namespace) do
    case Secret.delete(kubeconfig, namespace, @sftp_cred_secret) do
      :ok -> :ok
      {:error, %Error{reason: :not_found}} -> :ok
      # coveralls-ignore-next-line - defensive: a non-not_found Secret.delete error is rare
      {:error, _error} = error -> error
    end
  end

  defp resolve_kubeconfig do
    Client.kubeconfig()
  end

  defp generate_password do
    18
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end
end
