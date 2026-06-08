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

  alias FluxVale.Identity.Changes.SetUserFromOidc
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
      accept []

      argument :user_info, :map, allow_nil?: false
      argument :oauth_tokens, :map, allow_nil?: false

      upsert? true
      upsert_identity :unique_oidc_sub
      upsert_fields [:email, :confirmed_at, :updated_at]

      change AshAuthentication.GenerateTokenChange
      change SetUserFromOidc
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

  # NOTE: If Authentik changes a user's email to one already used by another
  # FluxVale user, the upsert on unique_oidc_sub will violate unique_email.
  # Acceptable pre-launch (zero users). Post-launch, handle with a dedicated
  # email-change flow or remove unique_email in favor of unique_oidc_sub.
  identities do
    identity :unique_email, [:email]
    identity :unique_oidc_sub, [:oidc_sub], nils_distinct?: true
  end
end
