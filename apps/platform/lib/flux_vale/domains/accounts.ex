defmodule FluxVale.Accounts do
  @moduledoc """
  Accounts domain for organizations and memberships.

  An Organization is the ownership entity for platform resources (wallets, and
  eventually pods/apps). Every user gets a default Organization created at
  signup (see fluxvale-ge3.2). Users are linked to organizations through
  Memberships, which is the access model policies resolve against.

  This domain intentionally has no JSON:API exposure yet — it is a backend
  model. Routes/types will be added when a consumer (an orgs listing endpoint or
  the billing frontend) needs them.
  """
  use Ash.Domain,
    otp_app: :flux_vale

  alias FluxVale.Accounts.Operations
  alias FluxVale.Accounts.Organization
  alias FluxVale.Identity.User

  require Ash.Query

  resources do
    resource Organization
    resource FluxVale.Accounts.Membership
  end

  @doc """
  Looks up the personal Organization owned by `user_id`.

  Delegates to `FluxVale.Accounts.Operations.personal_org_for_user/1`.
  Used by webhook handlers (Dodo Payments) where only the user id is available
  in the request metadata, not a full User struct.
  """
  @spec personal_org_for_user(String.t()) :: {:ok, Organization.t()} | :none
  defdelegate personal_org_for_user(user_id), to: Operations

  @doc """
  Provisions a personal Organization + owner Membership for a user.

  Idempotent: returns the existing org (as `{:ok, org, false}`) if the user
  already owns one, without creating a duplicate. On first signup, creates the
  org and returns `{:ok, org, true}` — the `created` flag lets callers perform
  one-time side effects (e.g. granting welcome credits) without re-running them
  on re-login.

  The org's `name` and `slug` are both set to the user's `username` (unique by
  construction, and already in the slug format). Runs with `authorize?: false`
  because the Membership create policy forbids actor-driven creation —
  provisioning is a system operation performed at signup (OIDC register via
  `ProvisionPersonalOrg`, and dev-login).

  Atomic: org and membership creation share a single transaction, so a
  membership failure rolls back the org (no orphan orgs to poison later
  idempotency checks).
  """
  @spec provision_personal_org(User.t()) ::
          {:ok, Organization.t(), boolean()} | {:error, term()}
  def provision_personal_org(user) do
    case owned_organization(user) do
      {:ok, org} ->
        {:ok, org, false}

      :none ->
        with {:ok, org} <- create_personal_org(user) do
          {:ok, org, true}
        end
    end
  end

  @doc """
  Bang variant of `provision_personal_org/1`. Returns the org or raises.
  """
  @spec provision_personal_org!(User.t()) :: Organization.t()
  def provision_personal_org!(user) do
    {:ok, org, _created?} = provision_personal_org(user)
    org
  end

  # Returns `{:ok, org}` if the user already owns at least one organization, or
  # `:none` otherwise. Uses `read!` so a database failure raises rather than
  # surfacing an untestable error branch.
  defp owned_organization(user) do
    query =
      Organization
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(memberships.user_id == ^user.id and memberships.role == :owner)
      |> Ash.Query.limit(1)

    case Ash.read!(query, authorize?: false) do
      [org | _rest] -> {:ok, org}
      [] -> :none
    end
  end

  # Creates the Organization and its owner Membership in a single atomic Ash
  # create (the membership is wired via the `:members` managed relationship).
  # Using one action — rather than two creates in a raw transaction — keeps the
  # work atomic (no orphan org if the join fails) and lets Ash flush
  # notifications at its own transaction boundary.
  defp create_personal_org(user) do
    Organization
    |> Ash.Changeset.for_create(:create, %{name: user.username, slug: user.username})
    |> Ash.Changeset.manage_relationship(:members, [user], type: :append, authorize?: false)
    |> Ash.create(authorize?: false)
  end
end
