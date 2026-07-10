defmodule FluxValeWeb.AuthController do
  @moduledoc """
  Controller for session management endpoints.

  Handles:
  - Get current user
  - Logout
  """
  use FluxValeWeb, :controller

  alias FluxVale.Accounts
  alias FluxVale.Billing

  @doc """
  Get the current authenticated user.
  """
  def me(conn, _params) do
    case conn.assigns[:current_user] do
      nil ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Unauthorized"})

      user ->
        json(conn, %{
          data: %{
            id: user.id,
            email: to_string(user.email),
            confirmed_at: user.confirmed_at,
            last_sign_in_at: user.last_sign_in_at
          }
        })
    end
  end

  @doc """
  Logout the current user by clearing the session.

  If an OIDC ID token was stored during login, returns a JSON body with
  an `end_session_url` pointing to Authentik's RP-initiated logout endpoint
  (with `id_token_hint` and `post_logout_redirect_uri`). The frontend
  navigates to this URL so Authentik ends the SSO session and redirects
  back to the landing page.

  In dev mode (no ID token), returns an empty JSON body so the frontend
  falls back to redirecting to `/`.
  """
  def logout(conn, _params) do
    id_token = get_session(conn, :id_token)
    conn = configure_session(conn, drop: true)

    body =
      if id_token do
        %{end_session_url: build_end_session_url(id_token)}
      else
        %{}
      end

    json(conn, body)
  end

  defp build_end_session_url(id_token) do
    authentik_config = Application.get_env(:flux_vale, :authentik, [])
    base_url = Keyword.get(authentik_config, :base_url, "http://localhost:9000")
    web_url = Application.get_env(:flux_vale, :web_url, "http://localhost:3000")

    end_session_endpoint = "#{String.trim_trailing(base_url, "/")}/end-session/"

    params =
      URI.encode_query(%{
        "id_token_hint" => id_token,
        "post_logout_redirect_uri" => "#{String.trim_trailing(web_url, "/")}/"
      })

    "#{end_session_endpoint}?#{params}"
  end

  if Application.compile_env(:flux_vale, :dev_routes) do
    @dev_email "dev@fluxvale.com"
    @dev_username "dev"

    @doc """
    Dev-only: create or find a hardcoded test user and set session cookie.
    """
    def dev_login(conn, _params) do
      user = find_or_create_dev_user()

      conn
      |> configure_session(renew: true)
      |> put_session(:user_id, user.id)
      |> json(%{
        data: %{
          id: user.id,
          email: to_string(user.email),
          username: user.username,
          confirmed_at: user.confirmed_at,
          last_sign_in_at: user.last_sign_in_at
        }
      })
    end

    defp find_or_create_dev_user do
      user =
        FluxVale.Identity.User
        |> Ash.Changeset.for_create(:create, %{email: @dev_email, username: @dev_username})
        |> Ash.create!(upsert?: true, upsert_identity: :unique_email)

      # Provision a personal org so the dev user mirrors a real signup.
      # Grant welcome credits only on first org creation.
      case Accounts.provision_personal_org(user) do
        {:ok, org, true} -> Billing.grant_welcome_credits(org)
        {:ok, _org, false} -> :ok
      end

      user
    end
  end
end
