defmodule FluxVale.Identity.User do
  @moduledoc """
  User resource for authentication and identity management.

  Supports Authentik OIDC authentication with just-in-time user provisioning.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Identity,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshAuthentication]

  alias FluxVale.Identity.Changes.SetUserFromOidc
  alias FluxVale.Identity.Secrets

  postgres do
    table "users"
    repo FluxVale.Repo
  end

  authentication do
    tokens do
      enabled?(true)
      store_all_tokens?(true)
      token_resource(FluxVale.Identity.Token)
      signing_secret(Secrets)
      require_token_presence_for_authentication?(true)
    end

    strategies do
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
    define :get_by_email, args: [:email]
  end

  actions do
    defaults [:read, :destroy, create: [:email], update: []]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    read :get_by_email do
      argument :email, :ci_string, allow_nil?: false
      get? true
      filter expr(email == ^arg(:email))
    end

    create :register_with_authentik do
      accept []

      argument :user_info, :map, allow_nil?: false
      argument :oauth_tokens, :map, allow_nil?: false

      upsert? true
      upsert_identity :unique_email
      upsert_fields [:oidc_sub, :email, :confirmed_at, :last_sign_in_at, :updated_at]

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

  # The upsert on unique_email handles the case where an OIDC provider changes
  # the sub claim format (e.g., Authentik's 2026.x upgrade hashed sub values).
  # The user is matched by email, and oidc_sub is updated to the new value.
  # Risk: if an Authentik admin changes a user's email to match another user's,
  # the second login would overwrite the first user's oidc_sub. Acceptable in a
  # single-tenant system where we control Authentik.
  identities do
    identity :unique_email, [:email]
    identity :unique_oidc_sub, [:oidc_sub], nils_distinct?: true
  end
end
