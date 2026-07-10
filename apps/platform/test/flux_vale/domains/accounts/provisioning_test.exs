defmodule FluxVale.Accounts.ProvisioningTest do
  @moduledoc """
  Unit tests for `FluxVale.Accounts.provision_personal_org/1` — the signup
  provisioning orchestration (fluxvale-ge3.2).
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Accounts
  alias FluxVale.Accounts.Membership
  alias FluxVale.Accounts.Organization

  describe "provision_personal_org/1" do
    test "creates an organization + owner membership named after the user" do
      user = build_user(username: "alice")

      assert {:ok, org, true} = Accounts.provision_personal_org(user)

      assert org.name == "alice"
      assert org.slug == "alice"

      memberships = owned_memberships(user)
      assert length(memberships) == 1

      membership = hd(memberships)
      assert membership.organization_id == org.id
      assert membership.role == :owner
    end

    test "is idempotent: a second call returns the same org and adds nothing" do
      user = build_user(username: "bob")

      assert {:ok, first, true} = Accounts.provision_personal_org(user)
      assert {:ok, second, false} = Accounts.provision_personal_org(user)

      assert first.id == second.id
      assert length(owned_memberships(user)) == 1
      assert org_count_for_slug("bob") == 1
    end

    test "derives both name and slug from the username" do
      user = build_user(username: "carol-daniels")

      assert {:ok, org, true} = Accounts.provision_personal_org(user)

      assert org.slug == "carol-daniels"
      assert org.name == "carol-daniels"
    end
  end

  describe "provision_personal_org!/1" do
    test "returns the org on success" do
      user = build_user(username: "dave")

      assert %Organization{name: "dave", slug: "dave"} = Accounts.provision_personal_org!(user)
    end
  end

  defp owned_memberships(user) do
    all = Membership.read!(authorize?: false)
    Enum.filter(all, fn m -> m.user_id == user.id and m.role == :owner end)
  end

  defp org_count_for_slug(slug) do
    all = Organization.read!(authorize?: false)
    Enum.count(all, fn o -> o.slug == slug end)
  end
end
