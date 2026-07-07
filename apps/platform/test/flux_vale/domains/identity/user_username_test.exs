defmodule FluxVale.Identity.UserUsernameTest do
  use FluxVale.DataCase, async: true

  alias Ash.Error.Invalid
  alias FluxVale.Identity.User

  # Registers a user via the OIDC action with the given user_info claims.
  defp register(user_info) do
    User
    |> Ash.Changeset.for_create(:register_with_authentik, %{
      user_info: user_info,
      oauth_tokens: %{}
    })
    |> Ash.create()
  end

  describe "OIDC username derivation" do
    test "sets username from preferred_username" do
      {:ok, user} =
        register(%{
          "sub" => "authentik-sub-alice",
          "email" => "alice@example.com",
          "email_verified" => true,
          "preferred_username" => "alice"
        })

      assert user.username == "alice"
    end

    test "sanitizes preferred_username to the slug format" do
      {:ok, user} =
        register(%{
          "sub" => "authentik-sub-bob",
          "email" => "bob@example.com",
          "email_verified" => true,
          "preferred_username" => "Bob.The-Builder"
        })

      assert user.username == "bob-the-builder"
    end

    test "falls back to the email local-part when preferred_username is absent" do
      {:ok, user} =
        register(%{
          "sub" => "authentik-sub-carol",
          "email" => "carol.daniels@example.com",
          "email_verified" => true
        })

      assert user.username == "carol-daniels"
    end

    test "falls back to user-<sub prefix> when preferred_username and email are unusable" do
      {:ok, user} =
        register(%{
          "sub" => "abcdefgh",
          "email" => "x@y.io",
          "email_verified" => true,
          # Too short to sanitize into a valid username.
          "preferred_username" => "x"
        })

      assert user.username == "user-abcdefgh"
    end

    test "errors when no usable identity claim is present" do
      # No sub, email, or preferred_username — derive_username returns nil and
      # set_username adds an error (alongside the sub/email-required errors).
      assert {:error, %Invalid{}} = register(%{})
    end
  end

  describe "set-once semantics" do
    test "re-registration (upsert) does not overwrite the existing username" do
      {:ok, _first} =
        register(%{
          "sub" => "authentik-sub-dave",
          "email" => "dave@example.com",
          "email_verified" => true,
          "preferred_username" => "dave"
        })

      # A later login arrives with a *different* preferred_username.
      {:ok, again} =
        register(%{
          "sub" => "authentik-sub-dave",
          "email" => "dave@example.com",
          "email_verified" => true,
          "preferred_username" => "dave-new-name"
        })

      assert again.username == "dave"
    end
  end

  describe ":create action" do
    test "accepts an explicit username" do
      {:ok, user} =
        User
        |> Ash.Changeset.for_create(:create, %{
          email: "explicit@example.com",
          username: "explicit-handle"
        })
        |> Ash.create()

      assert user.username == "explicit-handle"
    end
  end

  describe "constraints" do
    test "enforces a unique username" do
      build_user(username: "taken-handle")

      assert {:error, %Invalid{}} =
               User
               |> Ash.Changeset.for_create(:create, %{
                 email: "dupe@example.com",
                 username: "taken-handle"
               })
               |> Ash.create()
    end

    test "rejects usernames that do not match the slug format" do
      assert {:error, %Invalid{}} =
               User
               |> Ash.Changeset.for_create(:create, %{
                 email: "bad@example.com",
                 username: "Bad Name!"
               })
               |> Ash.create()
    end

    test "rejects usernames shorter than 3 characters" do
      assert {:error, %Invalid{}} =
               User
               |> Ash.Changeset.for_create(:create, %{email: "short@example.com", username: "ab"})
               |> Ash.create()
    end
  end
end
