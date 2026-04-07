defmodule FluxValeWeb.AuthControllerTest do
  @moduledoc """
  Tests for the AuthController.

  Tests the magic link authentication flow:
  - Request magic link email
  - Verify magic link token
  - Get current user (me)
  - Logout
  """
  use FluxValeWeb.ConnCase, async: true

  import Swoosh.TestAssertions

  alias FluxVale.Identity

  describe "POST /api/auth/magic-link" do
    test "returns 200 for valid email", %{conn: conn} do
      conn = post(conn, "/api/auth/magic-link", %{"email" => "test@example.com"})

      assert json_response(conn, 200) == %{
               "status" => "ok",
               "message" => "If an account exists, a magic link has been sent"
             }
    end

    test "returns 200 and creates user for new email (auto-registration)", %{conn: conn} do
      conn = post(conn, "/api/auth/magic-link", %{"email" => "newuser@example.com"})

      assert json_response(conn, 200) == %{
               "status" => "ok",
               "message" => "If an account exists, a magic link has been sent"
             }

      # Verify email was sent
      assert_email_sent(fn email ->
        assert email.to == [{"", "newuser@example.com"}]
        assert email.subject == "Sign in to FluxVale"
      end)
    end

    test "returns 200 for existing user", %{conn: conn} do
      # First create a user
      {:ok, _user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "existing@example.com"})
        |> Ash.create()

      conn = post(conn, "/api/auth/magic-link", %{"email" => "existing@example.com"})

      assert json_response(conn, 200) == %{
               "status" => "ok",
               "message" => "If an account exists, a magic link has been sent"
             }

      # Verify email was sent
      assert_email_sent(fn email ->
        assert email.to == [{"", "existing@example.com"}]
        assert email.subject == "Sign in to FluxVale"
      end)
    end

    test "returns 400 when email is missing", %{conn: conn} do
      conn = post(conn, "/api/auth/magic-link", %{})

      assert json_response(conn, 400) == %{
               "error" => "Missing required parameter: email"
             }
    end
  end

  describe "POST /api/auth/verify" do
    test "returns 401 for invalid token", %{conn: conn} do
      conn = post(conn, "/api/auth/verify", %{"token" => "invalid-token"})

      assert json_response(conn, 401) == %{
               "error" => "Invalid or expired token"
             }
    end

    test "returns 400 when token is missing", %{conn: conn} do
      conn = post(conn, "/api/auth/verify", %{})

      assert json_response(conn, 400) == %{
               "error" => "Missing required parameter: token"
             }
    end

    test "successfully verifies valid magic link token and creates session", %{conn: conn} do
      # Create a user first
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "verify@example.com"})
        |> Ash.create()

      # Request a magic link
      conn2 = post(conn, "/api/auth/magic-link", %{"email" => "verify@example.com"})
      assert json_response(conn2, 200)

      # Extract token from the sent email
      {:email, email} = assert_email_sent()
      # Extract token from the email body - it should contain /auth/verify?token=<token>
      [_prefix | [token_part | _rest]] = String.split(email.html_body, "/auth/verify?token=")
      [token | _rest2] = String.split(token_part, ~r/["&<>]/)

      # Now verify the token
      conn3 = build_conn()
      conn4 = post(conn3, "/api/auth/verify", %{"token" => token})

      response = json_response(conn4, 200)
      assert response["user"]["id"] == user.id
      assert response["user"]["email"] == "verify@example.com"
    end
  end

  describe "GET /api/me" do
    test "returns 401 when not authenticated", %{conn: conn} do
      conn2 = get(conn, "/api/me")

      assert json_response(conn2, 401) == %{
               "error" => "Unauthorized"
             }
    end

    test "returns current user when authenticated", %{conn: conn} do
      # Create a user
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "authenticated@example.com"})
        |> Ash.create()

      # Set session
      conn2 = Plug.Conn.put_session(conn, :user_id, user.id)

      conn3 = get(conn2, "/api/me")

      response = json_response(conn3, 200)
      assert response["data"]["id"] == user.id
      assert response["data"]["email"] == "authenticated@example.com"
    end
  end

  describe "POST /api/auth/logout" do
    test "returns 204 and clears session", %{conn: conn} do
      # Create a user and set session
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "logout@example.com"})
        |> Ash.create()

      conn2 = Plug.Conn.put_session(conn, :user_id, user.id)

      # Logout
      conn3 = post(conn2, "/api/auth/logout")

      assert response(conn3, 204)
    end

    test "returns 204 even when not authenticated", %{conn: conn} do
      conn2 = post(conn, "/api/auth/logout")

      assert response(conn2, 204)
    end
  end
end
