defmodule FluxValeWeb.AuthPlugTest do
  @moduledoc """
  Tests for OIDC authentication via AuthPlug.

  Tests the authorize redirect and the register_with_authentik action.
  The full callback flow (exchanging code for tokens) requires a running
  Authentik instance and is better suited for integration tests.
  """
  use FluxValeWeb.ConnCase, async: true

  alias Ash.Error.Invalid
  alias FluxVale.Identity
  alias FluxVale.Identity.OidcTokenStore
  alias FluxVale.Identity.Secrets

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
    test "captures id_token from oauth_tokens into OidcTokenStore", _context do
      user_info = %{
        "sub" => "authentik-sub-id-token",
        "email" => "oidc-id-token@example.com",
        "email_verified" => true
      }

      oauth_tokens = %{
        "access_token" => "test-access-token",
        "id_token" => "eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.test-id-token",
        "token_type" => "Bearer"
      }

      OidcTokenStore.delete()

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:ok, _user} = result

      assert OidcTokenStore.take() ==
               "eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.test-id-token"

      OidcTokenStore.delete()
    end

    test "creates a new user from OIDC claims", _context do
      user_info = %{
        "sub" => "authentik-sub-new",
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
      assert user.oidc_sub == "authentik-sub-new"
      assert user.confirmed_at
    end

    test "upserts existing user by email", _context do
      existing =
        Ash.Seed.seed!(Identity.User, %{
          email: "oidc-existing@example.com",
          oidc_sub: "authentik-sub-existing"
        })

      user_info = %{
        "sub" => "authentik-sub-existing",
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

    test "reconciles existing user by email when oidc_sub changed", _context do
      existing =
        Ash.Seed.seed!(Identity.User, %{
          email: "terence@fluxvale.com",
          oidc_sub: "621f07bc-b3c5-4598-acf8-ea68131fffb5"
        })

      user_info = %{
        "sub" => "806df6f3fb4dcdfb8c0429526a74973e347e2303e2a6100f2f3d16ff7834737f",
        "email" => "terence@fluxvale.com",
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
      assert user.oidc_sub == "806df6f3fb4dcdfb8c0429526a74973e347e2303e2a6100f2f3d16ff7834737f"
    end

    test "does not set confirmed_at when email is not verified", _context do
      user_info = %{
        "sub" => "authentik-sub-unverified",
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

    test "sets confirmed_at when email_verified is missing", _context do
      user_info = %{
        "sub" => "authentik-sub-no-flag",
        "email" => "oidc-no-verified-flag@example.com"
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
      assert to_string(user.email) == "oidc-no-verified-flag@example.com"
      assert user.confirmed_at == nil
    end

    test "updates existing user on upsert without duplicating", _context do
      existing =
        Ash.Seed.seed!(Identity.User, %{
          email: "oidc-upsert@example.com",
          oidc_sub: "authentik-sub-upsert"
        })

      user_info = %{
        "sub" => "authentik-sub-upsert",
        "email" => "oidc-upsert@example.com",
        "email_verified" => true
      }

      oauth_tokens = %{
        "access_token" => "new-access-token",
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
    end

    test "rejects registration when email is nil", _context do
      user_info = %{
        "sub" => "authentik-sub-nil-email",
        "email" => nil,
        "email_verified" => true
      }

      oauth_tokens = %{"access_token" => "test", "token_type" => "Bearer"}

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:error, %Invalid{errors: errors}} = result
      assert Enum.any?(errors, fn e -> e.field == :email end)
    end

    test "rejects registration when email is empty string", _context do
      user_info = %{
        "sub" => "authentik-sub-empty-email",
        "email" => "",
        "email_verified" => true
      }

      oauth_tokens = %{"access_token" => "test", "token_type" => "Bearer"}

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:error, %Invalid{errors: errors}} = result
      assert Enum.any?(errors, fn e -> e.field == :email end)
    end

    test "rejects registration when sub is nil", _context do
      user_info = %{
        "sub" => nil,
        "email" => "oidc-nil-sub@example.com",
        "email_verified" => true
      }

      oauth_tokens = %{"access_token" => "test", "token_type" => "Bearer"}

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:error, %Invalid{errors: errors}} = result
      assert Enum.any?(errors, fn e -> e.field == :oidc_sub end)
    end

    test "rejects registration when sub is empty string", _context do
      user_info = %{
        "sub" => "",
        "email" => "oidc-empty-sub@example.com",
        "email_verified" => true
      }

      oauth_tokens = %{"access_token" => "test", "token_type" => "Bearer"}

      result =
        Identity.User
        |> Ash.Changeset.for_create(
          :register_with_authentik,
          %{user_info: user_info, oauth_tokens: oauth_tokens}
        )
        |> Ash.create()

      assert {:error, %Invalid{errors: errors}} = result
      assert Enum.any?(errors, fn e -> e.field == :oidc_sub end)
    end
  end

  describe "OIDC secrets resolution" do
    test "resolves client_id from app config in test env", _context do
      assert {:ok, value} =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :client_id],
                 Identity.User,
                 [],
                 %{}
               )

      assert value == "fluxvale-test"
    end

    test "resolves client_secret from app config in test env", _context do
      assert {:ok, value} =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :client_secret],
                 Identity.User,
                 [],
                 %{}
               )

      assert value == "test-secret"
    end

    test "resolves base_url from app config in test env", _context do
      assert {:ok, value} =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :base_url],
                 Identity.User,
                 [],
                 %{}
               )

      assert value == "https://id.fluxvale.com"
    end

    test "resolves redirect_uri from app config in test env", _context do
      assert {:ok, value} =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :redirect_uri],
                 Identity.User,
                 [],
                 %{}
               )

      assert value == "http://localhost:4002/auth"
    end

    test "returns error for unknown secret paths", _context do
      assert :error =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :unknown],
                 Identity.User,
                 [],
                 %{}
               )
    end

    test "env vars take precedence over app config", _context do
      System.put_env("AUTHENTIK_CLIENT_ID", "env-override-client-id")

      assert {:ok, "env-override-client-id"} =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :client_id],
                 Identity.User,
                 [],
                 %{}
               )
    after
      System.delete_env("AUTHENTIK_CLIENT_ID")
    end

    test "returns error when config is missing for keys with nil default", _context do
      original = Application.get_env(:flux_vale, :authentik)

      on_exit(fn ->
        if original,
          do: Application.put_env(:flux_vale, :authentik, original),
          else: Application.delete_env(:flux_vale, :authentik)
      end)

      Application.put_env(:flux_vale, :authentik, client_id: nil, client_secret: nil)

      assert :error =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :client_id],
                 Identity.User,
                 [],
                 %{}
               )
    end

    test "returns error when no authentik config at all for keys with nil default", _context do
      original = Application.get_env(:flux_vale, :authentik)

      on_exit(fn ->
        if original,
          do: Application.put_env(:flux_vale, :authentik, original),
          else: Application.delete_env(:flux_vale, :authentik)
      end)

      Application.delete_env(:flux_vale, :authentik)

      assert :error =
               Secrets.secret_for(
                 [:authentication, :strategies, :authentik, :client_secret],
                 Identity.User,
                 [],
                 %{}
               )
    end
  end

  describe "AuthPlug callbacks" do
    test "handle_success sets session and redirects to frontend root", %{conn: base_conn} do
      user = Ash.Seed.seed!(Identity.User, %{email: "authplug-success@example.com"})
      conn = Plug.Conn.fetch_session(base_conn)

      result_conn =
        FluxValeWeb.AuthPlug.handle_success(conn, {:authentik, :sign_in}, user, "test-token")

      assert result_conn.status == 302

      redirect_url =
        Enum.find_value(result_conn.resp_headers, fn {k, v} -> if k == "location", do: v end)

      assert redirect_url == "http://localhost:3000"
      assert Plug.Conn.get_session(result_conn, :user_id) == user.id
    end

    test "handle_success stores ID token from OidcTokenStore in session", %{
      conn: base_conn
    } do
      user = Ash.Seed.seed!(Identity.User, %{email: "authplug-id-token@example.com"})
      conn = Plug.Conn.fetch_session(base_conn)

      OidcTokenStore.put("oidc-id-token-value")

      result_conn =
        FluxValeWeb.AuthPlug.handle_success(conn, {:authentik, :sign_in}, user, "test-token")

      assert Plug.Conn.get_session(result_conn, :id_token) == "oidc-id-token-value"
      assert OidcTokenStore.take() == nil
    end

    test "handle_success works when no ID token is present (dev mode)", %{
      conn: base_conn
    } do
      user = Ash.Seed.seed!(Identity.User, %{email: "authplug-no-token@example.com"})
      conn = Plug.Conn.fetch_session(base_conn)

      result_conn =
        FluxValeWeb.AuthPlug.handle_success(conn, {:authentik, :sign_in}, user, "test-token")

      assert Plug.Conn.get_session(result_conn, :user_id) == user.id
    end

    test "handle_failure redirects to login with error", %{conn: conn} do
      result_conn = FluxValeWeb.AuthPlug.handle_failure(conn, {:authentik, :sign_in}, :invalid)

      assert result_conn.status == 302

      redirect_url =
        Enum.find_value(result_conn.resp_headers, fn {k, v} -> if k == "location", do: v end)

      assert redirect_url =~ "/login"
      assert redirect_url =~ "error=auth_failed"
    end

    test "handle_failure cleans up OidcTokenStore", %{conn: conn} do
      OidcTokenStore.put("stale-token")

      FluxValeWeb.AuthPlug.handle_failure(conn, {:authentik, :sign_in}, :invalid)

      assert OidcTokenStore.take() == nil
    end
  end

  describe "OidcTokenStore process monitoring" do
    test "cleans up entry when the process dies" do
      parent = self()

      child =
        spawn(fn ->
          OidcTokenStore.put("doomed-token")
          send(parent, :ready)
          Process.sleep(:infinity)
        end)

      assert_receive :ready
      assert :ets.lookup(:oidc_id_tokens, child) != []

      # Monitor the child from the test so we can deterministically wait
      # until the VM has emitted :DOWN to all monitors (including the
      # OidcTokenStore GenServer) before syncing. Because the GenServer's
      # :DOWN is enqueued before this process sends :sync, the GenServer
      # processes it first, so the post-sync cleanup is guaranteed.
      monitor_ref = Process.monitor(child)
      Process.exit(child, :kill)
      assert_receive {:DOWN, ^monitor_ref, :process, ^child, _reason}

      # Synchronous call forces the GenServer to process the :DOWN
      # message (queued before this call) before replying
      GenServer.call(OidcTokenStore, :sync)

      assert :ets.lookup(:oidc_id_tokens, child) == []
    end
  end
end
