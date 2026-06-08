defmodule FluxValeWeb.AuthPlugTest do
  @moduledoc """
  Tests for OIDC authentication via AuthPlug.

  Tests the authorize redirect and the register_with_authentik action.
  The full callback flow (exchanging code for tokens) requires a running
  Authentik instance and is better suited for integration tests.
  """
  use FluxValeWeb.ConnCase, async: true

  alias FluxVale.Identity

  describe "GET /auth/authentik (OIDC request phase)" do
    test "authentik OIDC strategy is registered on User resource", _context do
      {:ok, strategy} = AshAuthentication.Info.strategy(FluxVale.Identity.User, :authentik)
      assert strategy.name == :authentik
      assert strategy.provider == :oidc
      assert strategy.registration_enabled? == true
      assert strategy.register_action_name == :register_with_authentik
    end

    test "/auth/user/authentik route is forwarded to AuthPlug", %{conn: conn} do
      conn = get(conn, "/auth/user/authentik")

      assert conn.status in [302, 401]
    end
  end

  describe "register_with_authentik action" do
    test "creates a new user from OIDC claims", _context do
      user_info = %{
        "email" => "oidc-new@example.com",
        "email_verified" => true,
        "name" => "Test User"
      }

      oauth_tokens = %{
        "access_token" => "test-access-token",
        "token_type" => "Bearer"
      }

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:ok, user} = result
      assert to_string(user.email) == "oidc-new@example.com"
      assert user.confirmed_at
    end

    test "upserts existing user by email", _context do
      existing =
        Ash.Seed.seed!(Identity.User, %{email: "oidc-existing@example.com"})

      user_info = %{
        "email" => "oidc-existing@example.com",
        "email_verified" => true
      }

      oauth_tokens = %{
        "access_token" => "test-access-token",
        "token_type" => "Bearer"
      }

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:ok, user} = result
      assert user.id == existing.id
      assert to_string(user.email) == "oidc-existing@example.com"
    end

    test "does not set confirmed_at when email is not verified", _context do
      user_info = %{
        "email" => "oidc-unverified@example.com",
        "email_verified" => false
      }

      oauth_tokens = %{
        "access_token" => "test-access-token",
        "token_type" => "Bearer"
      }

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:ok, user} = result
      assert to_string(user.email) == "oidc-unverified@example.com"
      assert user.confirmed_at == nil
    end
  end

  describe "magic link routes (regression)" do
    test "POST /api/auth/magic-link still works", %{conn: conn} do
      conn = post(conn, "/api/auth/magic-link", %{"email" => "regression@example.com"})

      assert json_response(conn, 200) == %{
               "status" => "ok",
               "message" => "If an account exists, a magic link has been sent"
             }
    end
  end
end
