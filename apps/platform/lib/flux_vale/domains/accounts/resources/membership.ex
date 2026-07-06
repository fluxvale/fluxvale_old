defmodule FluxVale.Accounts.Membership do
  @moduledoc """
  Membership join resource linking a User to an Organization with a role.

  This is the access model: an actor may access organizations they have a
  membership in. A user appears at most once per organization (enforced by the
  `unique_user_per_org` identity).
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "memberships"
    repo FluxVale.Repo

    # The composite unique_user_per_org index leads on organization_id, so
    # user_id-only lookups (e.g. "which orgs does this actor belong to?",
    # used by the Organization read policy) need their own index.
    custom_indexes do
      index [:user_id]
    end
  end

  code_interface do
    domain FluxVale.Accounts
    define :create
    define :read
    define :destroy
    define :get_by_id, args: [:id]
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:role, :organization_id, :user_id]
    ]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end
  end

  policies do
    # An actor may read/destroy memberships for organizations they belong to.
    policy action_type(:read) do
      authorize_if relates_to_actor_via([:organization, :members])
    end

    # Membership creation is a system operation: it is performed by the signup
    # provisioning flow (fluxvale-ge3.2) with `authorize?: false`. User-driven
    # invitations/role-changes are deferred. Forbid actor-driven creation here
    # so no caller can grant themselves (or anyone) owner access to an org.
    policy action_type(:create) do
      forbid_if always()
    end

    # Like create, membership destruction is a system operation (e.g. org/user
    # teardown runs with `authorize?: false`). Forbidding actor-driven destroy
    # closes the symmetric gap to the create policy: otherwise any member could
    # remove any other member (or owner) from the org. "Leave org" / role-based
    # removal arrive with team invitations in a later epic.
    policy action_type(:destroy) do
      forbid_if always()
    end
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :role, FluxVale.Accounts.Membership.Role do
      allow_nil? false
      default :owner
      public? true
    end

    create_timestamp :inserted_at do
      public? true
    end

    update_timestamp :updated_at do
      public? true
    end
  end

  relationships do
    belongs_to :organization, FluxVale.Accounts.Organization do
      allow_nil? false
      public? true
    end

    belongs_to :user, FluxVale.Identity.User do
      allow_nil? false
      public? true
    end
  end

  identities do
    identity :unique_user_per_org, [:organization_id, :user_id]
  end
end
