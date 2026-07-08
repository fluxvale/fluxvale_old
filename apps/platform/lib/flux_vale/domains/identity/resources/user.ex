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

  alias FluxVale.Identity.Changes.ProvisionPersonalOrg
  alias FluxVale.Identity.Changes.SetUserFromOidc
  alias FluxVale.Identity.Secrets

  require Logger

  # PATs are long-lived so headless clients (Bruno smoke, the future CLI) don't
  # re-mint constantly. AshAuthentication's default token lifetime is 7 days.
  @pat_lifetime_seconds 365 * 24 * 60 * 60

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
    define :mint_pat, args: [:email], action: :mint_pat
  end

  actions do
    defaults [:read, :destroy, create: [:email, :username], update: []]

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

    # Mints a long-lived personal-access-token (PAT) for the user with the given
    # email, for use as `Authorization: Bearer <token>` by headless clients
    # (Bruno smoke, the future CLI). Invalidation is via `Token.revoke/1`.
    action :mint_pat, :string do
      description "Mints a long-lived PAT for the user with the given email."
      argument :email, :ci_string, allow_nil?: false

      run fn input, _context ->
        case get_by_email(input.arguments.email, authorize?: false) do
          {:ok, user} ->
            exp = System.system_time(:second) + @pat_lifetime_seconds

            case AshAuthentication.Jwt.token_for_user(user, %{"exp" => exp}) do
              {:ok, token, _claims} ->
                # Audit the mint without logging the token value itself.
                Logger.info("PAT minted for user #{input.arguments.email}")
                {:ok, token}

              # coveralls-ignore-next-line - defensive: needs a broken JWT signing secret to trigger
              :error ->
                {:error, Ash.Error.to_error_class("failed to generate token")}
            end

          {:error, _reason} = error ->
            error
        end
      end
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
      change ProvisionPersonalOrg
    end
  end

  validations do
    validate match(:username, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/),
      on: :create,
      message: "must contain only lowercase alphanumeric characters and hyphens"

    validate string_length(:username, min: 3, max: 39),
      on: :create
  end

  attributes do
    uuid_primary_key :id

    attribute :email, :ci_string do
      allow_nil? false
      public? true
    end

    # Identity handle for the personal-account model. Populated at signup from
    # the OIDC `preferred_username` claim (sanitized) or a dev-login default.
    # Set once on first create; not in register_with_authentik's upsert_fields,
    # so it is never silently overwritten on re-login.
    attribute :username, :string do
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
    identity :unique_username, [:username]
    identity :unique_oidc_sub, [:oidc_sub], nils_distinct?: true
  end
end
