defmodule FluxValeWeb.Plugs.AuthenticateTest do
  @moduledoc """
  Tests for the Authenticate plug.
  """
  use FluxValeWeb.ConnCase, async: true

  alias AshAuthentication.Jwt
  alias AshAuthentication.TokenResource.Actions
  alias FluxVale.Identity
  alias FluxValeWeb.Plugs.Authenticate

  describe "call/2 with a session cookie" do
    test "assigns nil when no session", %{conn: conn} do
      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Authenticate.call([])

      assert conn2.assigns.current_user == nil
    end

    test "assigns user when valid session exists", %{conn: conn} do
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "test@example.com"})
        |> Ash.create()

      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Plug.Conn.put_session(:user_id, user.id)

      conn3 = Authenticate.call(conn2, [])

      assert conn3.assigns.current_user.id == user.id
      assert to_string(conn3.assigns.current_user.email) == "test@example.com"
    end

    test "assigns nil when user_id not found", %{conn: conn} do
      non_existent_id = Ash.UUID.generate()

      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Plug.Conn.put_session(:user_id, non_existent_id)

      conn3 = Authenticate.call(conn2, [])

      assert conn3.assigns.current_user == nil
    end
  end

  describe "call/2 with a bearer token (PAT)" do
    setup do
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "pat-owner@example.com"})
        |> Ash.create()

      {:ok, token, _claims} = Jwt.token_for_user(user)
      {:ok, user: user, token: token}
    end

    test "assigns the user from a valid PAT", %{conn: conn, token: token, user: user} do
      conn2 =
        conn
        |> Plug.Conn.put_req_header("authorization", "Bearer #{token}")
        |> Authenticate.call([])

      assert conn2.assigns.current_user.id == user.id
    end

    test "assigns nil when no bearer token and no session", %{conn: conn} do
      assert Authenticate.call(conn, []).assigns.current_user == nil
    end

    test "assigns nil for a revoked PAT", %{conn: conn, token: token} do
      :ok = Actions.revoke(FluxVale.Identity.Token, token)

      conn2 =
        conn
        |> Plug.Conn.put_req_header("authorization", "Bearer #{token}")
        |> Authenticate.call([])

      assert conn2.assigns.current_user == nil
    end

    test "assigns nil for a malformed authorization header", %{conn: conn} do
      conn2 =
        conn
        |> Plug.Conn.put_req_header("authorization", "Bearer not-a-real-token")
        |> Authenticate.call([])

      assert conn2.assigns.current_user == nil
    end

    # A present-but-invalid bearer must fall through to the session — revoking a
    # PAT must not also kill the owner's web (OIDC) session. Pins the fallback
    # so a future refactor can't silently break it.
    test "falls back to the session when the bearer token is invalid", %{conn: conn} do
      {:ok, other} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "session-user@example.com"})
        |> Ash.create()

      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Plug.Conn.put_session(:user_id, other.id)
        |> Plug.Conn.put_req_header("authorization", "Bearer not-a-real-token")
        |> Authenticate.call([])

      assert conn2.assigns.current_user.id == other.id
    end

    test "assigns nil for an expired PAT", %{conn: conn} do
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "expired@example.com"})
        |> Ash.create()

      past = DateTime.to_unix(DateTime.utc_now()) - 10
      {:ok, token, _claims} = Jwt.token_for_user(user, %{"exp" => past})

      conn2 =
        conn
        |> Plug.Conn.put_req_header("authorization", "Bearer #{token}")
        |> Authenticate.call([])

      assert conn2.assigns.current_user == nil
    end

    # A bearer token takes precedence over the session — confirming the
    # bearer-first, session-fallback ordering. Session has a *different* user;
    # the bearer token's owner must win.
    test "prefers a bearer token over the session", %{conn: conn, token: token, user: user} do
      {:ok, other} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "other@example.com"})
        |> Ash.create()

      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Plug.Conn.put_session(:user_id, other.id)
        |> Plug.Conn.put_req_header("authorization", "Bearer #{token}")
        |> Authenticate.call([])

      assert conn2.assigns.current_user.id == user.id
    end
  end

  describe "PAT expiry override (create_pat's long-lived tokens)" do
    # AshAuthentication's default token lifetime is 7 days — too short for a CLI/API
    # key. create_pat passes a far-future exp via extra_claims; this confirms the
    # override takes precedence over Joken's generated exp.
    test "a custom exp claim overrides the default lifetime" do
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "exp-check@example.com"})
        |> Ash.create()

      now = DateTime.to_unix(DateTime.utc_now())
      far = now + 365 * 24 * 60 * 60
      {:ok, _token, claims} = Jwt.token_for_user(user, %{"exp" => far})

      assert claims["exp"] == far
      assert div(far - now, 24 * 60 * 60) > 300
    end
  end
end
