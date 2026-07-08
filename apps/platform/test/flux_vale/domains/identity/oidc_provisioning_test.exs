defmodule FluxVale.Identity.OidcProvisioningTest do
  @moduledoc """
  Tests that OIDC registration provisions a personal org (fluxvale-ge3.2).

  The provisioning runs as an `after_action` on `register_with_authentik`; the
  idempotency guard keeps it from duplicating under that action's upsert.
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Accounts.Membership
  alias FluxVale.Accounts.Organization
  alias FluxVale.Identity.User

  defp register(user_info) do
    User
    |> Ash.Changeset.for_create(:register_with_authentik, %{
      user_info: user_info,
      oauth_tokens: %{}
    })
    |> Ash.create()
  end

  describe "OIDC signup provisioning" do
    test "provisions a personal org + owner membership on first registration" do
      {:ok, user} =
        register(%{
          "sub" => "authentik-sub-prov",
          "email" => "prov@example.com",
          "email_verified" => true,
          "preferred_username" => "prov-user"
        })

      memberships = memberships_for(user.id)
      assert length(memberships) == 1
      assert hd(memberships).role == :owner

      [org] = orgs_for_member(hd(memberships).organization_id)

      assert org.slug == "prov-user"
      assert org.name == "prov-user"
    end

    test "does not duplicate the org or membership on re-registration (upsert)" do
      claims = %{
        "sub" => "authentik-sub-dup",
        "email" => "dup@example.com",
        "email_verified" => true,
        "preferred_username" => "dup-user"
      }

      assert {:ok, first} = register(claims)
      assert {:ok, second} = register(claims)
      assert first.id == second.id

      assert length(memberships_for(first.id)) == 1
      assert length(orgs_by_slug("dup-user")) == 1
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
