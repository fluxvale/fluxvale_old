defmodule FluxVale.Infrastructure.SftpCredential do
  @moduledoc """
  Per-pod SFTP credential resource.

  Models the SFTP credential lifecycle as a singleton sub-resource of a Pod,
  exposed via RESTful CRUD under `/pods/:pod_id/sftp`:

    | Method   | Route                | Action  | Semantic         |
    |----------|----------------------|---------|------------------|
    | POST     | /pods/:pod_id/sftp   | enable  | Create (enable)  |
    | GET      | /pods/:pod_id/sftp   | by_pod  | Read (status)    |
    | PATCH    | /pods/:pod_id/sftp   | rotate  | Update (rotate)  |
    | DELETE   | /pods/:pod_id/sftp   | disable | Destroy (revoke) |

  The password lives in a K8s Secret (`app-sftp-creds`) — never in the DB.
  The `sftpgo_user_id` attribute stores the SFTPGo gateway user's numeric id
  for rotate/disable operations. The Pod's `sftp_enabled` boolean is flipped
  as a denormalized cache by the create/destroy actions.
  """

  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Infrastructure,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  alias Ash.Error.Changes.InvalidAttribute
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.SftpGo
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod

  require Logger

  @sftp_cred_secret "app-sftp-creds"

  json_api do
    type "sftp_credential"

    routes do
      base "/pods"

      post :enable,
        route: "/:pod_id/sftp",
        # coveralls-ignore-start - JSON:API response-layer fn; exercised via HTTP, not unit tests
        metadata: fn _subject, result, _request ->
          %{credentials: Map.get(result.__metadata__, :sftp_credentials, %{})}
        end

      get :by_pod, route: "/:pod_id/sftp"

      patch :rotate,
        route: "/:pod_id/sftp",
        read_action: :by_pod,
        metadata: fn _subject, result, _request ->
          %{credentials: Map.get(result.__metadata__, :sftp_credentials, %{})}
          # coveralls-ignore-stop
        end

      delete :disable, route: "/:pod_id/sftp", read_action: :by_pod
    end
  end

  postgres do
    table "sftp_credentials"
    repo FluxVale.Repo
  end

  code_interface do
    domain FluxVale.Infrastructure
    define :by_pod, args: [:pod_id], action: :by_pod, get?: true
  end

  actions do
    defaults [:read]

    read :by_pod do
      description "Fetches the SFTP credential for a pod."
      argument :pod_id, :uuid, allow_nil?: false, public?: true
      get? true
      filter expr(pod_id == ^arg(:pod_id))
    end

    create :enable do
      description "Provisions SFTP credentials on the gateway and enables file access for the pod."
      accept []
      argument :pod_id, :uuid, allow_nil?: false, public?: true

      change fn changeset, _context ->
        pod_id = Ash.Changeset.get_argument(changeset, :pod_id)
        actor = changeset.context[:private][:actor]
        pod = credentials_pod(pod_id)

        cond do
          is_nil(actor) ->
            Ash.Changeset.add_error(changeset, "authentication required")

          pod.user_id != actor.id ->
            Ash.Changeset.add_error(changeset,
              field: :pod_id,
              message: "not authorized to manage SFTP for this pod"
            )

          pod.sftp_enabled ->
            Ash.Changeset.add_error(changeset,
              field: :pod_id,
              message: "SFTP is already enabled for this pod"
            )

          true ->
            case provision(pod) do
              {:ok, %{sftpgo_user_id: user_id, password: password}} ->
                changeset
                |> Ash.Changeset.change_attribute(:sftpgo_user_id, user_id)
                |> Ash.Changeset.change_attribute(:pod_id, pod_id)
                |> Ash.Changeset.put_context(:sftp, %{password: password})
                |> Ash.Changeset.after_action(fn cs, credential ->
                  flip_pod_sftp_enabled(credential.pod_id, true)

                  creds = %{
                    hostname: gateway_host(),
                    username: SftpGo.gateway_username(credential.pod_id),
                    password: get_in(cs.context, [:sftp, :password])
                  }

                  {:ok, Ash.Resource.put_metadata(credential, :sftp_credentials, creds)}
                end)

              {:error, error} ->
                Ash.Changeset.add_error(changeset,
                  field: :pod_id,
                  message: format_sftp_error(error)
                )
            end
        end
      end
    end

    update :rotate do
      description "Rotates the SFTP password and returns the new credentials."
      accept []
      require_atomic? false

      change fn changeset, _context ->
        credential = changeset.data

        Ash.Changeset.after_action(changeset, fn _cs, updated ->
          case rotate_password(updated) do
            {:ok, creds} ->
              {:ok, Ash.Resource.put_metadata(updated, :sftp_credentials, creds)}

            {:error, error} ->
              {:error, sftp_ash_error(error)}
          end
        end)
      end
    end

    destroy :disable do
      description "Revokes SFTP access: deletes the gateway user and credential Secret."
      require_atomic? false

      change fn changeset, _context ->
        credential = changeset.data

        Ash.Changeset.before_action(changeset, fn cs ->
          case deprovision(credential) do
            :ok ->
              flip_pod_sftp_enabled(credential.pod_id, false)
              cs

            {:error, error} ->
              Ash.Changeset.add_error(cs, field: :pod_id, message: format_sftp_error(error))
          end
        end)
      end
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via([:pod, :user])
    end

    policy action_type(:create) do
      authorize_if actor_present()
    end

    policy action_type(:update) do
      authorize_if relates_to_actor_via([:pod, :user])
    end

    policy action_type(:destroy) do
      authorize_if relates_to_actor_via([:pod, :user])
    end
  end

  validations do
    validate present(:sftpgo_user_id),
      on: :create,
      message: "is required"
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    # The SFTPGo gateway user's numeric id. Set by the enable action's change
    # module (not client-provided). allow_nil? true + explicit validation
    # follows the Pod derived-field pattern.
    attribute :sftpgo_user_id, :integer do
      allow_nil? true
      public? true
    end

    create_timestamp :inserted_at do
      public? true
    end

    update_timestamp :updated_at do
      public? true
    end
  end

  relationships do
    belongs_to :pod, Pod do
      allow_nil? false
      public? true
      attribute_writable? true
    end
  end

  identities do
    identity :unique_pod, [:pod_id]
  end

  ## Credential provisioning helpers

  defp credentials_pod(pod_id) do
    Pod.get_by_id!(pod_id, authorize?: false)
  end

  defp provision(pod) do
    pod_id = to_string(pod.id)
    gateway_password = generate_password()
    sidecar_password = generate_password()
    client = SftpGo.new()
    payload = SftpGo.build_gateway_user(pod_id, gateway_password, sidecar_password)

    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig(cluster),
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

  defp rotate_password(credential) do
    new_password = generate_password()
    client = SftpGo.new()

    with {:ok, pod} <- Pod.get_by_id(credential.pod_id, authorize?: false),
         {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig(cluster),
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

  defp deprovision(credential) do
    client = SftpGo.new()

    with {:ok, pod} <- Pod.get_by_id(credential.pod_id, authorize?: false),
         {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig(cluster),
         :ok <- SftpGo.delete_user(client, credential.sftpgo_user_id) do
      safe_delete_secret(kubeconfig, pod.namespace)
    end
  end

  defp flip_pod_sftp_enabled(pod_id, enabled) do
    pod = Pod.get_by_id!(pod_id, authorize?: false)

    result =
      pod
      |> Ash.Changeset.for_update(:update, %{}, authorize?: false)
      |> Ash.Changeset.force_change_attribute(:sftp_enabled, enabled)
      |> Ash.update()

    case result do
      {:ok, _pod} ->
        :ok

      {:error, error} ->
        Logger.error("Failed to flip sftp_enabled for pod #{pod_id}: #{inspect(error)}")
    end
  end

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

  defp resolve_kubeconfig(cluster) do
    case cluster.kubeconfig_path do
      nil ->
        Client.kubeconfig()

      path ->
        {:error, "custom kubeconfig path not supported for SFTP credential operations: #{path}"}
    end
  end

  defp gateway_host do
    Application.get_env(:flux_vale, :sftp_go, [])[:gateway_host] || "localhost"
  end

  defp generate_password do
    18
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end

  defp format_sftp_error(%{message: message}) when is_binary(message), do: message
  defp format_sftp_error(message) when is_binary(message), do: message

  # coveralls-ignore-start - defensive: all known errors have a :message field or are strings
  defp format_sftp_error(other), do: "SFTP operation failed: #{inspect(other)}"
  # coveralls-ignore-stop

  defp sftp_ash_error(error) do
    InvalidAttribute.exception(
      field: :sftpgo_user_id,
      message: format_sftp_error(error)
    )
  end
end
