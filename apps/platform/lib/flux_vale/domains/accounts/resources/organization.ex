defmodule FluxVale.Accounts.Organization do
  @moduledoc """
  Organization resource — the ownership entity for platform resources.

  An organization owns wallets (and eventually pods/apps). Users access an
  organization through Memberships. Every user gets a default organization
  created at signup, named after them (GitHub-style).
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Accounts.Membership

  postgres do
    table "organizations"
    repo FluxVale.Repo
  end

  code_interface do
    domain FluxVale.Accounts
    define :create
    define :read
    define :update
    define :destroy
    define :get_by_id, args: [:id]
    define :get_by_slug, args: [:slug]
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:name, :slug],
      update: [:name]
    ]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    read :get_by_slug do
      argument :slug, :string, allow_nil?: false
      get? true
      filter expr(slug == ^arg(:slug))
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via(:members)
    end

    policy action_type(:create) do
      authorize_if actor_present()
    end

    # NOTE: once team invitations land (a later epic), gate update/destroy on
    # the actor having an :owner membership rather than any membership. Today
    # every membership is :owner (provisioning only creates owners), so this is
    # safe.
    policy action_type(:update) do
      authorize_if relates_to_actor_via(:members)
    end

    policy action_type(:destroy) do
      authorize_if relates_to_actor_via(:members)
    end
  end

  validations do
    validate match(:slug, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/),
      on: :create,
      message: "must contain only lowercase alphanumeric characters and hyphens"
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :slug, :string do
      allow_nil? false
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
    has_many :memberships, Membership do
      public? true
    end

    many_to_many :members, FluxVale.Identity.User do
      through Membership
      public? true
    end
  end

  identities do
    identity :unique_slug, [:slug]
    identity :unique_name, [:name]
  end
end
