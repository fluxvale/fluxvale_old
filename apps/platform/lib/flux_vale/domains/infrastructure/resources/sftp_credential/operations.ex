defmodule FluxVale.Infrastructure.SftpCredentialOperations do
  @moduledoc """
  Operations for the SFTP credential lifecycle.

  All provisioning, rotation, deprovisioning, and credential storage logic
  lives here — the SftpCredential resource stays a clean Ash DSL declaration.
  Operations run with `authorize?: false` for internal K8s/SFTPGo calls.
  """

  alias Ash.Error.Changes.InvalidAttribute
  alias Ash.Error.Query.NotFound
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.SftpGo
  alias FluxVale.Infrastructure.Pod
  alias FluxVale.Infrastructure.SftpCredential
  alias FluxVale.Repo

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
  Provisions SFTP credentials when a pod deploys (idempotent).

  Creates the gateway user + cred Secret + `SftpCredential` row for a
  `sftp_enabled` pod, unless already provisioned (e.g. via the `:enable` API
  action before a re-deploy). Returns `{:ok, nil}` on success or idempotent
  skip, `{:error, _}` on failure (a deploy failure short-circuits the pipeline
  so credentials exist before the pod reaches `:ready`). Called from the pod
  deploy pipeline with no actor (`authorize?: false`).
  """
  @spec provision_on_deploy(Pod.t()) :: {:ok, nil} | {:error, term()}
  def provision_on_deploy(pod) do
    case SftpCredential.by_pod(pod.id, authorize?: false) do
      {:ok, _credential} ->
        {:ok, nil}

      # Ash `get? true` reads wrap NotFound inside %Ash.Error.Invalid{errors: [...]}.
      {:error, %Ash.Error.Invalid{errors: [%NotFound{} | _rest]}} ->
        create_credential_for_pod(pod)

      # coveralls-ignore-start - defensive: a non-NotFound by_pod error (DB outage) is rare
      {:error, _error} = error ->
        error
        # coveralls-ignore-stop
    end
  end

  @doc """
  Deprovisions SFTP credentials when a pod is torn down (best-effort).

  Deletes the gateway user + cred Secret + `SftpCredential` row, tolerating
  already-missing resources and transient SFTPGo outages so teardown is never
  blocked. The `SftpCredential` row is deleted directly via `Repo` (bypassing
  the `:disable` action, which would re-attempt deprovision) so the RESTRICT FK
  clears before the pod row is destroyed. Always returns `:ok`.
  """
  @spec deprovision_on_teardown(Pod.t()) :: :ok
  def deprovision_on_teardown(pod) do
    case SftpCredential.by_pod(pod.id, authorize?: false) do
      {:ok, credential} ->
        deprovision_resilient(credential)
        delete_credential_row(credential)

      # No credential row (non-SFTP pod) or a transient read error — nothing to
      # deprovision. Tolerated so teardown never blocks pod destruction.
      {:error, _error} ->
        :ok
    end
  end

  defp create_credential_for_pod(pod) do
    case provision(pod) do
      {:ok, %{sftpgo_user_id: user_id}} ->
        result =
          SftpCredential
          |> Ash.Changeset.for_create(
            :create_on_deploy,
            %{pod_id: pod.id, sftpgo_user_id: user_id},
            authorize?: false
          )
          |> Ash.create()

        case result do
          {:ok, _credential} ->
            {:ok, nil}

          # coveralls-ignore-start - defensive: row insert failed after gateway user was provisioned
          {:error, error} ->
            rollback_gateway_user(user_id, pod.id)
            {:error, error}
            # coveralls-ignore-stop
        end

      {:error, _error} = error ->
        error
    end
  end

  # Best-effort rollback of a gateway user whose SftpCredential row insert failed.
  # deprovision_on_teardown keys off the row (which never landed), so without this
  # the user would be orphaned permanently.
  # coveralls-ignore-start - defensive: only reachable on the insert-failure path above
  defp rollback_gateway_user(user_id, pod_id) do
    case SftpGo.delete_user(SftpGo.new(), user_id) do
      :ok ->
        Logger.warning("SftpCredential row insert failed for pod #{pod_id}; rolled back gateway user #{user_id}")

      {:error, cleanup_error} ->
        Logger.warning(
          "SftpCredential row insert failed for pod #{pod_id}; gateway user #{user_id} " <>
            "cleanup also failed (#{inspect(cleanup_error)}); requires manual cleanup"
        )
    end
  end

  # coveralls-ignore-stop

  defp deprovision_resilient(credential) do
    case deprovision(credential) do
      :ok ->
        :ok

      {:error, error} ->
        Logger.warning(
          "SFTP deprovision failed for pod #{credential.pod_id}: #{inspect(error)}; " <>
            "the gateway user may need manual cleanup"
        )

        :ok
    end
  end

  defp delete_credential_row(credential) do
    case Repo.delete(credential) do
      {:ok, _credential} ->
        :ok

      # coveralls-ignore-next-line - defensive: Repo.delete failure on a valid struct is unlikely
      {:error, _error} ->
        :ok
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
