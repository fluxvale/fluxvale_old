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

  All provisioning/rotation/deprovisioning orchestration lives in
  `FluxVale.Infrastructure.SftpCredentialOperations`.
  """

  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Infrastructure,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Infrastructure.SftpCredentialOperations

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

    create :create_on_deploy do
      description """
      Internal: persists the SftpCredential row after deploy-path provisioning.

      Not actor-gated (called from the pod deploy pipeline with `authorize?: false`);
      has no JSON:API route. The gateway user + cred Secret are provisioned by
      `SftpCredentialOperations.provision_on_deploy/1` before this action runs.
      """

      accept []
      argument :pod_id, :uuid, allow_nil?: false
      argument :sftpgo_user_id, :integer, allow_nil?: false

      change fn changeset, _context ->
        changeset
        |> Ash.Changeset.change_attribute(:pod_id, Ash.Changeset.get_argument(changeset, :pod_id))
        |> Ash.Changeset.change_attribute(
          :sftpgo_user_id,
          Ash.Changeset.get_argument(changeset, :sftpgo_user_id)
        )
      end
    end

    create :enable do
      description "Provisions SFTP credentials on the gateway and enables file access for the pod."
      accept []
      argument :pod_id, :uuid, allow_nil?: false, public?: true

      change fn changeset, _context ->
        pod_id = Ash.Changeset.get_argument(changeset, :pod_id)
        actor = changeset.context[:private][:actor]
        pod = SftpCredentialOperations.fetch_pod(pod_id)

        cond do
          is_nil(actor) or pod.user_id != actor.id ->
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
            case SftpCredentialOperations.provision(pod) do
              {:ok, %{sftpgo_user_id: user_id, password: password}} ->
                changeset
                |> Ash.Changeset.change_attribute(:sftpgo_user_id, user_id)
                |> Ash.Changeset.change_attribute(:pod_id, pod_id)
                |> Ash.Changeset.put_context(:sftp, %{password: password})
                |> Ash.Changeset.after_action(fn cs, credential ->
                  SftpCredentialOperations.flip_pod_sftp_enabled(credential.pod_id, true)

                  {:ok,
                   Ash.Resource.put_metadata(
                     credential,
                     :sftp_credentials,
                     SftpCredentialOperations.credential_metadata(
                       credential.pod_id,
                       get_in(cs.context, [:sftp, :password])
                     )
                   )}
                end)

              {:error, error} ->
                Ash.Changeset.add_error(changeset,
                  field: :pod_id,
                  message: SftpCredentialOperations.format_error(error)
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
          case SftpCredentialOperations.rotate_password(updated) do
            {:ok, creds} ->
              {:ok, Ash.Resource.put_metadata(updated, :sftp_credentials, creds)}

            {:error, error} ->
              {:error, SftpCredentialOperations.to_ash_error(error)}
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
          case SftpCredentialOperations.deprovision(credential) do
            :ok ->
              SftpCredentialOperations.flip_pod_sftp_enabled(credential.pod_id, false)
              cs

            {:error, error} ->
              Ash.Changeset.add_error(cs,
                field: :pod_id,
                message: SftpCredentialOperations.format_error(error)
              )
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
    # (not client-provided). allow_nil? true + explicit validation follows the
    # Pod derived-field pattern.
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
    belongs_to :pod, FluxVale.Infrastructure.Pod do
      allow_nil? false
      public? true
      attribute_writable? true
    end
  end

  identities do
    identity :unique_pod, [:pod_id]
  end
end
