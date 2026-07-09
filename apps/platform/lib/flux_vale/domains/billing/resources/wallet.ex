defmodule FluxVale.Billing.Wallet do
  @moduledoc """
  A credit balance owned by an Organization.

  One wallet per organization (`unique_org` identity). The balance is not a
  stored column — it is a live `sum` aggregate over the wallet's
  `CreditTransaction` ledger, so it is always correct and never drifts out of
  sync with the ledger. `FluxVale.Billing.ensure_wallet/1` provisions a wallet
  for an org (idempotent), and `FluxVale.Billing.post/5` posts ledger entries
  against it.

  Actors may read a wallet for an org they belong to (via membership). Wallet
  creation is a system operation (run with `authorize?: false`).
  """

  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Billing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Billing.CreditTransaction

  postgres do
    table "billing_wallets"
    repo FluxVale.Repo
  end

  code_interface do
    domain FluxVale.Billing
    define :read
    define :get_by_id, args: [:id]
    define :get_by_organization, args: [:organization_id]
    define :create
  end

  actions do
    defaults [:read, create: [:organization_id]]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    read :get_by_organization do
      argument :organization_id, :uuid, allow_nil?: false
      get? true
      filter expr(organization_id == ^arg(:organization_id))
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via([:organization, :members])
    end

    policy action_type(:create) do
      forbid_if always()
    end
  end

  attributes do
    uuid_primary_key :id do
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

    has_many :credit_transactions, CreditTransaction do
      public? true
    end
  end

  aggregates do
    sum :balance, :credit_transactions, :amount, default: 0
  end

  identities do
    identity :unique_org, [:organization_id]
  end
end
