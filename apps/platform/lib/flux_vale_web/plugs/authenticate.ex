defmodule FluxValeWeb.Plugs.Authenticate do
  @moduledoc """
  Plug to authenticate requests via a bearer token or the session cookie.

  Headless clients (Bruno smoke, the future CLI) send an AshAuthentication
  token as `Authorization: Bearer <token>`. Web clients use the Authentik OIDC
  session cookie. The bearer header is checked first; if absent or invalid, the
  plug falls back to the session. The resolved user (or `nil`) is assigned to
  `conn.assigns.current_user` for `SetAshActor`.

  Note: revoking a PAT only invalidates the bearer token — the owner's web
  (OIDC) session, if any, is unaffected and continues to authenticate.
  """

  import Plug.Conn

  alias AshAuthentication.Plug.Helpers
  alias FluxVale.Identity.User

  @doc false
  @spec init(keyword) :: keyword
  def init(opts), do: opts

  @doc """
  Call the plug - resolves the current user from a bearer token or the session
  and assigns it to conn.
  """
  @spec call(Plug.Conn.t(), keyword) :: Plug.Conn.t()
  def call(conn, _opts) do
    user = user_from_bearer(conn) || user_from_session(conn)
    assign(conn, :current_user, user)
  end

  # AshAuthentication verifies the JWT, requires an unrevoked token record
  # (require_token_presence_for_authentication? is enabled), loads the user, and
  # assigns current_user on the returned conn.
  defp user_from_bearer(conn) do
    if bearer_token?(conn) do
      Helpers.retrieve_from_bearer(conn, :flux_vale).assigns[:current_user]
    end
  end

  defp bearer_token?(conn) do
    conn
    |> get_req_header("authorization")
    |> Enum.any?(&String.starts_with?(&1, "Bearer "))
  end

  defp user_from_session(conn) do
    case get_session(conn, :user_id) do
      nil ->
        nil

      user_id ->
        case User.get_by_id(user_id) do
          {:ok, user} -> user
          {:error, _reason} -> nil
        end
    end
  end
end
