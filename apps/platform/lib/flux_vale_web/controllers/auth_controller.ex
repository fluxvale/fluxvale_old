defmodule FluxValeWeb.AuthController do
  @moduledoc """
  Controller for authentication endpoints.

  Handles magic link authentication flow:
  - Request magic link email
  - Verify magic link token
  - Get current user
  - Logout
  """
  use FluxValeWeb, :controller

  alias AshAuthentication.Strategy
  alias FluxVale.Identity

  @doc """
  Request a magic link to be sent to the provided email.

  Always returns 200 OK to prevent email enumeration attacks.
  """
  def request_magic_link(conn, %{"email" => email}) do
    strategy = AshAuthentication.Info.strategy!(Identity.User, :magic_link)

    # Use the Strategy protocol to request a magic link
    # This will create a user if they don't exist (registration_enabled: true)
    # and send the magic link email
    case Strategy.action(strategy, :request, %{"email" => email}) do
      :ok ->
        json(conn, %{status: "ok", message: "If an account exists, a magic link has been sent"})

      # coveralls-ignore-start - defensive: would require complex mocking to trigger
      {:error, _reason} ->
        # Still return 200 to prevent email enumeration
        json(conn, %{status: "ok", message: "If an account exists, a magic link has been sent"})
        # coveralls-ignore-stop
    end
  end

  def request_magic_link(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Missing required parameter: email"})
  end

  @doc """
  Verify a magic link token and create a session.
  """
  def verify_magic_link(conn, %{"token" => token}) do
    strategy = AshAuthentication.Info.strategy!(Identity.User, :magic_link)

    case Strategy.action(strategy, :sign_in, %{"token" => token}) do
      {:ok, user} ->
        # Prevent session fixation attacks by renewing session
        conn =
          conn
          |> configure_session(renew: true)
          |> put_session(:user_id, user.id)

        json(conn, %{
          user: %{
            id: user.id,
            email: to_string(user.email),
            confirmed_at: user.confirmed_at,
            last_sign_in_at: user.last_sign_in_at
          }
        })

      {:error, _reason} ->
        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid or expired token"})
    end
  end

  def verify_magic_link(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{error: "Missing required parameter: token"})
  end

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
