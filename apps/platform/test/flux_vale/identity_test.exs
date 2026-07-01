defmodule FluxVale.IdentityTest do
  use FluxVale.DataCase, async: true

  alias AshAuthentication.Jwt
  alias FluxVale.Identity

  describe "create_pat/1" do
    test "mints a token that authenticates as the owner" do
      {:ok, user} =
        Identity.User
        |> Ash.Changeset.for_create(:create, %{email: "pat-owner@example.com"})
        |> Ash.create()

      assert {:ok, token} = Identity.create_pat("pat-owner@example.com")
      assert is_binary(token)

      # The minted token decodes to the owning user's subject.
      assert {:ok, %{"sub" => subject}} = Jwt.peek(token)
      assert subject =~ user.id
    end

    test "mints a long-lived token (365 days, not the 7-day default)" do
      Identity.User
      |> Ash.Changeset.for_create(:create, %{email: "longlived@example.com"})
      |> Ash.create()

      assert {:ok, token} = Identity.create_pat("longlived@example.com")
      assert {:ok, %{"exp" => exp}} = Jwt.peek(token)

      days_out = div(exp - DateTime.to_unix(DateTime.utc_now()), 24 * 60 * 60)
      assert days_out > 300
    end

    test "returns {:error, :not_found} for an unknown email" do
      assert Identity.create_pat("nobody@example.com") == {:error, :not_found}
    end
  end

  describe "revoke_pat/1" do
    test "returns :ok for a valid token" do
      Identity.User
      |> Ash.Changeset.for_create(:create, %{email: "revoke@example.com"})
      |> Ash.create()

      assert {:ok, token} = Identity.create_pat("revoke@example.com")
      assert :ok = Identity.revoke_pat(token)
    end

    test "returns {:error, _} for a malformed token" do
      assert {:error, _reason} = Identity.revoke_pat("not-a-real-token")
    end

    # The end-to-end "a revoked PAT no longer authenticates" is covered by the
    # Authenticate plug test — `retrieve_from_bearer` rejects it after revocation.
  end
end
