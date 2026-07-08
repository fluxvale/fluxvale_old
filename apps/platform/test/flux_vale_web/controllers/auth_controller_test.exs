defmodule FluxValeWeb.AuthControllerTest do
  @moduledoc """
  Tests for the AuthController session management endpoints.
  """
  use FluxValeWeb.ConnCase, async: true

  alias FluxVale.Accounts.Membership
  alias FluxVale.Accounts.Organization

  describe "GET /api/me" do
    test "returns 401 when not authenticated", %{conn: conn} do
      conn2 = get(conn, "/api/me")

      assert json_response(conn2, 401) == %{
               "error" => "Unauthorized"
             }
    end

    test "returns current user when authenticated", %{conn: conn} do
      user = build_user(%{email: "authenticated@example.com"})

      conn2 = Plug.Conn.put_session(conn, :user_id, user.id)

      conn3 = get(conn2, "/api/me")

      response = json_response(conn3, 200)
      assert response["data"]["id"] == user.id
      assert response["data"]["email"] == "authenticated@example.com"
    end
  end

  describe "POST /api/auth/logout" do
    test "returns end_session_url when ID token is in session", %{conn: conn} do
      user = build_user(%{email: "logout@example.com"})

      conn2 =
        conn
        |> Plug.Conn.put_session(:user_id, user.id)
        |> Plug.Conn.put_session(:id_token, "test-id-token")

      conn3 = post(conn2, "/api/auth/logout")

      assert response(conn3, 200)

      body = json_response(conn3, 200)
      assert body["end_session_url"] =~ "end-session"
      assert body["end_session_url"] =~ "id_token_hint=test-id-token"
      assert body["end_session_url"] =~ "post_logout_redirect_uri="

      # Session is dropped
      conn4 = get(conn3, "/api/me")
      assert json_response(conn4, 401) == %{"error" => "Unauthorized"}
    end

    test "returns empty body when no ID token (dev mode)", %{conn: conn} do
      user = build_user(%{email: "dev-logout@example.com"})

      conn2 = Plug.Conn.put_session(conn, :user_id, user.id)

      conn3 = post(conn2, "/api/auth/logout")

      assert response(conn3, 200)
      assert json_response(conn3, 200) == %{}

      # Session is dropped
      conn4 = get(conn3, "/api/me")
      assert json_response(conn4, 401) == %{"error" => "Unauthorized"}
    end

    test "returns empty body when not authenticated", %{conn: conn} do
      conn2 = post(conn, "/api/auth/logout")

      assert response(conn2, 200)
      assert json_response(conn2, 200) == %{}
    end
  end

  describe "POST /api/auth/dev-login" do
    test "creates dev user and sets session", %{conn: conn} do
      conn2 = post(conn, "/api/auth/dev-login")

      assert %{
               "data" => %{
                 "email" => "dev@fluxvale.com",
                 "id" => _id
               }
             } = json_response(conn2, 200)

      conn3 = get(conn2, "/api/me")
      response = json_response(conn3, 200)
      assert response["data"]["email"] == "dev@fluxvale.com"
    end

    test "reuses existing dev user on subsequent calls", %{conn: conn} do
      conn2 = post(conn, "/api/auth/dev-login")
      first_id = json_response(conn2, 200)["data"]["id"]

      fresh_conn = Phoenix.ConnTest.init_test_session(Phoenix.ConnTest.build_conn(), %{})
      conn3 = post(fresh_conn, "/api/auth/dev-login")
      second_id = json_response(conn3, 200)["data"]["id"]

      assert first_id == second_id
    end

    test "provisions a personal org for the dev user", %{conn: conn} do
      conn2 = post(conn, "/api/auth/dev-login")
      dev_id = json_response(conn2, 200)["data"]["id"]

      memberships = memberships_for(dev_id)
      assert length(memberships) == 1
      assert hd(memberships).role == :owner

      [org] = orgs_for_member(hd(memberships).organization_id)
      assert org.slug == "dev"
    end

    test "does not duplicate the dev user's org on repeated login", %{conn: conn} do
      post(conn, "/api/auth/dev-login")

      fresh_conn = Phoenix.ConnTest.init_test_session(Phoenix.ConnTest.build_conn(), %{})
      post(fresh_conn, "/api/auth/dev-login")

      assert length(orgs_by_slug("dev")) == 1
    end
  end

  defp memberships_for(user_id) do
    all = Membership.read!(authorize?: false)
    Enum.filter(all, &(&1.user_id == user_id))
  end

  defp orgs_for_member(org_id) do
    all = Organization.read!(authorize?: false)
    Enum.filter(all, &(&1.id == org_id))
  end

  defp orgs_by_slug(slug) do
    all = Organization.read!(authorize?: false)
    Enum.filter(all, &(&1.slug == slug))
  end
end
