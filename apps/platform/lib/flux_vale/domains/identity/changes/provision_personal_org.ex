defmodule FluxVale.Identity.Changes.ProvisionPersonalOrg do
  @moduledoc """
  Provisions a personal Organization + owner Membership after a user registers.

  Wired into the `register_with_authentik` action so every OIDC signup gets an
  org for billing/ownership from its first session. Delegates to
  `FluxVale.Accounts.provision_personal_org/1`, which is idempotent (no-op if
  the user already owns an org) — safe under the action's `upsert? true`, since
  re-login runs the hook again. Runs within the registration transaction, so
  org/membership creation is atomic with user creation.
  """

  use Ash.Resource.Change

  alias FluxVale.Accounts
  alias FluxVale.Billing

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, user ->
      case Accounts.provision_personal_org(user) do
        {:ok, org, true} ->
          Billing.grant_welcome_credits(org)
          {:ok, user}

        {:ok, _org, false} ->
          {:ok, user}

        # coveralls-ignore-next-line - defensive: provisioning only fails on a DB error during signup
        {:error, error} ->
          {:error, error}
      end
    end)
  end
end
