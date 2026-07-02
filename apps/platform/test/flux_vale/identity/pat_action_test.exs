defmodule FluxVale.Identity.PatActionTest do
  use FluxVale.DataCase, async: true

  alias AshAuthentication.Jwt
  alias FluxVale.Identity.Token
  alias FluxVale.Identity.User

  describe "User.mint_pat/1" do
    test "mints a token that authenticates as the owner" do
      {:ok, user} =
        User
        |> Ash.Changeset.for_create(:create, %{email: "pat-owner@example.com"})
        |> Ash.create()

      assert {:ok, token} = User.mint_pat("pat-owner@example.com", authorize?: false)
      assert is_binary(token)

      assert {:ok, %{"sub" => subject}} = Jwt.peek(token)
      assert subject =~ user.id
    end

    test "mints a long-lived token (365 days, not the 7-day default)" do
      User
      |> Ash.Changeset.for_create(:create, %{email: "longlived@example.com"})
      |> Ash.create()

      assert {:ok, token} = User.mint_pat("longlived@example.com", authorize?: false)
      assert {:ok, %{"exp" => exp}} = Jwt.peek(token)

      days_out = div(exp - System.system_time(:second), 24 * 60 * 60)
      assert days_out > 300
    end

    test "returns {:error, _} for an unknown email" do
      assert {:error, _reason} = User.mint_pat("nobody@example.com", authorize?: false)
    end
  end

  describe "Token.revoke/1" do
    test "returns {:ok, _} for a valid token" do
      User
      |> Ash.Changeset.for_create(:create, %{email: "revoke@example.com"})
      |> Ash.create()

      assert {:ok, token} = User.mint_pat("revoke@example.com", authorize?: false)
      assert {:ok, _token_record} = Token.revoke(token, authorize?: false)
    end

    test "returns {:error, _} for a malformed token" do
      assert {:error, _reason} = Token.revoke("not-a-real-token", authorize?: false)
    end

    # The end-to-end "a revoked PAT no longer authenticates" is covered by the
    # Authenticate plug test — `retrieve_from_bearer` rejects it after revocation.
  end
end
