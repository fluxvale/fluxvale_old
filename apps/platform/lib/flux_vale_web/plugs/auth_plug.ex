defmodule FluxValeWeb.AuthPlug do
  @moduledoc """
  Authentication plug for AshAuthentication OIDC strategy.

  Handles OAuth2 request (redirect to Authentik) and callback phases.
  On success, stores the user in the session and redirects to the frontend.
  """
  use AshAuthentication.Plug, otp_app: :flux_vale

  @spec handle_success(Plug.Conn.t(), {atom(), atom()}, Ash.Resource.record(), String.t() | nil) ::
          Plug.Conn.t()
  def handle_success(conn, _activity, user, _token) do
    id_token = Process.get(:oidc_id_token)
    Process.delete(:oidc_id_token)

    conn
    |> configure_session(renew: true)
    |> put_session(:user_id, user.id)
    |> then(fn conn ->
      if id_token, do: put_session(conn, :id_token, id_token), else: conn
    end)
    |> redirect_to_frontend()
  end

  @spec handle_failure(Plug.Conn.t(), {atom(), atom()}, any()) :: Plug.Conn.t()
  def handle_failure(conn, activity, reason) do
    require Logger

    Logger.warning("Auth failed: activity=#{inspect(activity)} reason=#{inspect(reason)}")
    web_url = web_url()
    Phoenix.Controller.redirect(conn, external: "#{web_url}/login?error=auth_failed")
  end

  defp redirect_to_frontend(conn) do
    web_url = web_url()
    Phoenix.Controller.redirect(conn, external: "#{web_url}/dashboard")
  end

  defp web_url do
    Application.get_env(:flux_vale, :web_url, "http://localhost:3000")
  end
end
