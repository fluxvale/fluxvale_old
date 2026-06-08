defmodule FluxVale.Identity.User do
  @moduledoc """
  User resource for authentication and identity management.

  Supports magic link and Authentik OIDC authentication with just-in-time user provisioning.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Identity,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshAuthentication]

  alias FluxVale.Identity.Secrets
  alias FluxVale.Identity.Senders.MagicLinkSender

  postgres do
    table "users"
    repo FluxVale.Repo
  end

  authentication do
    tokens do
      enabled?(true)
      token_resource(FluxVale.Identity.Token)
      signing_secret(Secrets)
      require_token_presence_for_authentication?(true)
    end

    strategies do
      magic_link :magic_link do
        identity_field(:email)
        registration_enabled?(true)

        token_lifetime(Application.compile_env(:flux_vale, :magic_link_token_lifetime, {15, :minutes}))

        sender(MagicLinkSender)
      end

      oidc :authentik do
        client_id(Secrets)
        client_secret(Secrets)
        base_url(Secrets)
        redirect_uri(Secrets)
        authorization_params(scope: "openid email profile")
        nonce(true)
        registration_enabled?(true)
        register_action_name(:register_with_authentik)
      end
    end
  end

  code_interface do
    domain FluxVale.Identity
    define :get_by_id, args: [:id]
  end

  actions do
    defaults [:read, :destroy, create: [:email], update: []]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    create :register_with_authentik do
      argument :user_info, :map, allow_nil?: false
      argument :oauth_tokens, :map, allow_nil?: false

      upsert? true
      upsert_identity :unique_oidc_sub

      change AshAuthentication.GenerateTokenChange

      change fn changeset, _ctx ->
        user_info = Ash.Changeset.get_argument(changeset, :user_info)
        sub = user_info["sub"]
        email = user_info["email"]

        changeset =
          if is_nil(sub) or sub == "" do
            Ash.Changeset.add_error(changeset,
              field: :oidc_sub,
              message: "OIDC sub claim required for registration"
            )
          else
            Ash.Changeset.change_attribute(changeset, :oidc_sub, sub)
          end

        changeset =
          if is_nil(email) or email == "" do
            Ash.Changeset.add_error(changeset,
              field: :email,
              message: "Email required for registration"
            )
          else
            Ash.Changeset.change_attribute(changeset, :email, email)
          end

        changeset =
          if user_info["email_verified"] do
            Ash.Changeset.change_attribute(changeset, :confirmed_at, DateTime.utc_now())
          else
            changeset
          end

        changeset
      end
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :email, :ci_string do
      allow_nil? false
      public? true
    end

    attribute :oidc_sub, :string do
      allow_nil? true
      public? true
    end

    attribute :confirmed_at, :utc_datetime_usec do
      allow_nil? true
      public? true
    end

    attribute :last_sign_in_at, :utc_datetime_usec do
      allow_nil? true
      public? true
    end

    attribute :sudo_mode_until, :utc_datetime_usec do
      allow_nil? true
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  identities do
    identity :unique_email, [:email]
    identity :unique_oidc_sub, [:oidc_sub], nils_distinct?: true
  end
end
