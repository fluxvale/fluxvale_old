defmodule FluxVale.Accounts.OrganizationTest do
  use FluxVale.DataCase, async: true

  alias Ash.Error.Forbidden
  alias Ash.Error.Invalid
  alias FluxVale.Accounts.Membership
  alias FluxVale.Accounts.Organization
  alias FluxVale.Identity.User

  # Creates a user, an organization, and an owner membership linking them.
  # Mirrors what the signup provisioning hook (fluxvale-ge3.2) will do, but
  # Creates a user, an organization, and an owner membership linking them.
  # Mirrors what the signup provisioning hook (fluxvale-ge3.2) will do: org
  # creation is allowed for an authenticated actor, but membership creation is
  # a system operation (the create policy forbids actor-driven creation), so it
  # runs with `authorize?: false`.
  defp create_org_for_user(user, attrs) do
    org =
      %{name: "Acme", slug: "acme"}
      |> Map.merge(attrs)
      |> Organization.create!(actor: user)

    Membership.create!(
      %{organization_id: org.id, user_id: user.id, role: :owner},
      authorize?: false
    )

    org
  end

  describe "create" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "org-owner@example.com"})
      {:ok, user: user}
    end

    test "creates an organization with valid attributes", %{user: user} do
      org = Organization.create!(%{name: "Acme", slug: "acme"}, actor: user)

      assert org.name == "Acme"
      assert org.slug == "acme"
      assert org.id
      assert org.inserted_at
      assert org.updated_at
    end

    test "rejects slugs that do not match the format", %{user: user} do
      assert_raise Invalid, ~r/must contain only lowercase alphanumeric/, fn ->
        Organization.create!(%{name: "Bad", slug: "Bad Slug!"}, actor: user)
      end
    end

    test "enforces a unique slug", %{user: user} do
      Organization.create!(%{name: "First", slug: "dupe"}, actor: user)

      assert_raise Invalid, fn ->
        Organization.create!(%{name: "Second", slug: "dupe"}, actor: user)
      end
    end

    test "enforces a unique name", %{user: user} do
      Organization.create!(%{name: "Same Name", slug: "first"}, actor: user)

      assert_raise Invalid, fn ->
        Organization.create!(%{name: "Same Name", slug: "second"}, actor: user)
      end
    end
  end

  describe "access via membership" do
    test "a member can read their organization, a non-member cannot" do
      member = Ash.Seed.seed!(User, %{email: "member@example.com"})
      outsider = Ash.Seed.seed!(User, %{email: "outsider@example.com"})

      org = create_org_for_user(member, %{name: "Member Org", slug: "member-org"})

      visible =
        [actor: member]
        |> Organization.read!()
        |> Enum.map(& &1.id)

      assert org.id in visible

      # The outsider has no membership, so the policy filters them out entirely.
      assert Organization.read!(actor: outsider) == []
    end

    test "an actor cannot grant themselves a membership (system-only creation)" do
      member = Ash.Seed.seed!(User, %{email: "self-grant@example.com"})
      org = create_org_for_user(member, %{name: "Target", slug: "target"})
      outsider = Ash.Seed.seed!(User, %{email: "attacker@example.com"})

      # Membership creation is forbidden for actors (provisioning uses
      # authorize?: false), so an attacker cannot self-grant org access.
      assert_raise Forbidden, fn ->
        Membership.create!(
          %{organization_id: org.id, user_id: outsider.id, role: :owner},
          actor: outsider
        )
      end
    end

    test "an actor cannot destroy a membership (system-only)" do
      member = Ash.Seed.seed!(User, %{email: "destroy-target@example.com"})
      org = create_org_for_user(member, %{name: "Del", slug: "del"})

      [membership] = Membership.read!(authorize?: false)

      assert membership.organization_id == org.id

      # Symmetric to create: destruction is system-only, so a member cannot
      # remove their own or anyone else's membership via the actor path.
      assert_raise Forbidden, fn ->
        Membership.destroy!(membership, actor: member)
      end
    end

    test "a user appears at most once per organization" do
      member = Ash.Seed.seed!(User, %{email: "once@example.com"})
      org = create_org_for_user(member, %{name: "Solo", slug: "solo"})

      assert_raise Invalid, fn ->
        # authorize?: false bypasses the (forbidden) create policy so this
        # reaches the unique_user_per_org identity, which is what we assert.
        Membership.create!(
          %{organization_id: org.id, user_id: member.id, role: :member},
          authorize?: false
        )
      end
    end
  end

  describe "get_by_slug / get_by_id" do
    test "a member can look up their organization by slug or id" do
      member = Ash.Seed.seed!(User, %{email: "lookup@example.com"})
      org = create_org_for_user(member, %{name: "Lookup", slug: "lookup"})

      assert {:ok, found} = Organization.get_by_slug("lookup", actor: member)
      assert found.id == org.id

      assert {:ok, found} = Organization.get_by_id(org.id, actor: member)
      assert found.id == org.id
    end
  end
end
