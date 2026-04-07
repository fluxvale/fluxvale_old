defmodule FluxVale.Identity.User do
  @moduledoc """
  User resource for authentication and identity management.

  Uses magic link authentication (passwordless) with automatic user registration.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Identity,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshAuthentication]

  alias FluxVale.Identity.Senders.MagicLinkSender

  postgres do
    table "users"
    repo FluxVale.Repo
  end

  authentication do
    tokens do
      enabled?(true)
      token_resource(FluxVale.Identity.Token)
      signing_secret(FluxVale.Identity.Secrets)
      # Use JTI for session revocation on logout
      require_token_presence_for_authentication?(true)
    end

    strategies do
      magic_link :magic_link do
        # Use email as the identity field
        identity_field(:email)

        # Automatically create user on first sign-in
        registration_enabled?(true)

        # Token lifetime from config (default: 15 minutes)
        token_lifetime(Application.compile_env(:flux_vale, :magic_link_token_lifetime, {15, :minutes}))

        # Use our custom sender
        sender(MagicLinkSender)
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
  end

  attributes do
    uuid_primary_key :id

    attribute :email, :ci_string do
      allow_nil? false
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
  end
end
