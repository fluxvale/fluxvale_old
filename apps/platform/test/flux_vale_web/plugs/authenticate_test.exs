defmodule FluxValeWeb.Plugs.AuthenticateTest do
  @moduledoc """
  Tests for the Authenticate plug.
  """
  use FluxValeWeb.ConnCase, async: true

  alias FluxVale.Identity
  alias FluxValeWeb.Plugs.Authenticate

  describe "call/2" do
    test "assigns nil when no session", %{conn: conn} do
      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Authenticate.call([])

      assert conn2.assigns.current_user == nil
    end

    test "assigns user when valid session exists", %{conn: conn} do
      # Create a user using the Identity domain
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "test@example.com"})
        |> Ash.create()

      # Set session
      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Plug.Conn.put_session(:user_id, user.id)

      # Call the plug
      conn3 = Authenticate.call(conn2, [])

      assert conn3.assigns.current_user.id == user.id
      assert to_string(conn3.assigns.current_user.email) == "test@example.com"
    end

    test "assigns nil when user_id not found", %{conn: conn} do
      # Set a non-existent user_id in session
      non_existent_id = Ash.UUID.generate()

      conn2 =
        conn
        |> Plug.Conn.fetch_session()
        |> Plug.Conn.put_session(:user_id, non_existent_id)

      # Call the plug
      conn3 = Authenticate.call(conn2, [])

      assert conn3.assigns.current_user == nil
    end
  end
end
