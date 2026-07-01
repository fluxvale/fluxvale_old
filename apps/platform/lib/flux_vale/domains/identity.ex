defmodule FluxVale.Identity do
  @moduledoc """
  Identity domain for user management and authentication.
  """

  use Ash.Domain,
    otp_app: :flux_vale

  alias AshAuthentication.Jwt
  alias AshAuthentication.TokenResource.Actions
  alias FluxVale.Identity.Token
  alias FluxVale.Identity.User

  require Logger

  resources do
    resource Token
    resource User
  end

  # PATs are long-lived so headless clients (Bruno smoke, the future CLI) don't
  # re-mint constantly. The default AshAuthentication lifetime is 7 days.
  @pat_lifetime_seconds 365 * 24 * 60 * 60

  @doc """
  Mints a long-lived personal-access-token (PAT) for the user with the given
  email, for use as `Authorization: Bearer <token>` by headless clients.
  Invalidation is via `revoke_pat/1`.
  """
  @spec create_pat(String.t()) ::
          {:ok, String.t()} | {:error, :not_found | :token_generation_failed}
  def create_pat(email) do
    case User.get_by_email(email, authorize?: false) do
      {:ok, user} ->
        exp = DateTime.to_unix(DateTime.utc_now()) + @pat_lifetime_seconds

        case Jwt.token_for_user(user, %{"exp" => exp}) do
          {:ok, token, _claims} ->
            # Audit the mint without logging the token value itself.
            Logger.info("PAT minted for user #{email}")
            {:ok, token}

          # coveralls-ignore-next-line - defensive: Jwt signing failure requires a broken signing secret / Joken misconfig
          :error ->
            {:error, :token_generation_failed}
        end

      {:error, _reason} ->
        {:error, :not_found}
    end
  end

  @doc """
  Revokes a PAT so it no longer authenticates. Note: this only invalidates the
  bearer token — the owner's web (OIDC) session, if any, is unaffected.
  """
  @spec revoke_pat(String.t()) :: :ok | {:error, term}
  def revoke_pat(token) do
    case Actions.revoke(Token, token) do
      :ok ->
        Logger.info("PAT revoked")
        :ok

      {:error, reason} ->
        Logger.warning("PAT revocation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end
end
