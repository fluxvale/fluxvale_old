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

  if Application.compile_env(:flux_vale, :dev_routes) do
    @dev_email "dev@fluxvale.com"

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
          confirmed_at: user.confirmed_at,
          last_sign_in_at: user.last_sign_in_at
        }
      })
    end

    defp find_or_create_dev_user do
      email = @dev_email

      FluxVale.Identity.User
      |> Ash.Changeset.for_create(:create, %{email: email})
      |> Ash.create!(upsert?: true, upsert_identity: :unique_email)
    end
  end
end
