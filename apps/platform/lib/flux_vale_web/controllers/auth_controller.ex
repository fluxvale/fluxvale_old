defmodule FluxValeWeb.AuthController do
  @moduledoc """
  Controller for session management endpoints.

  Handles:
  - Get current user
  - Logout
  """
  use FluxValeWeb, :controller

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
  """
  def logout(conn, _params) do
    conn = configure_session(conn, drop: true)

    send_resp(conn, :no_content, "")
  end
end
