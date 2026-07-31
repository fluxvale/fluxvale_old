defmodule FluxVale.Billing.UsageRecord do
  @moduledoc """
  Append-only metering ledger: one row per Pod per settlement period.

  For each settlement, `FluxVale.Billing.settle_pod/1` computes the billable
  hours across the three allocation dimensions (cpu/ram/storage), converts them
  to an integer credit spend via the configured rate table, posts a `:usage`
  `:uncredit` against the owning org's `Wallet`, and writes this record as the
  durable, reconstructable usage trace. The linked `:credit_transaction` is the
  ledger entry that actually moved the balance.

  Like `CreditTransaction`, this resource is append-only (`:read` + `:create`
  only) and is a system operation: records are created by the billing machinery
  with `authorize?: false`. Actors may read usage for their own org's wallet.

  Not JSON:API-exposed (matches the rest of the `Billing` domain), so it does
  not appear in the OpenAPI spec and produces no `types.ts` churn.
  """

  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Billing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "billing_usage_records"
    repo FluxVale.Repo

    # Retain usage/accounting history when a pod is deleted — nilify the
    # reference rather than blocking deletion (fluxvale-h0l). Without this the
    # RESTRICT FK orphaned any metered pod (running pods are settled every 15m).
    references do
      reference :pod, on_delete: :nilify
    end
  end

  code_interface do
    domain FluxVale.Billing
    define :read
    define :get_by_id, args: [:id]
    define :create
  end

  actions do
    defaults [
      :read,
      create: [
        :pod_id,
        :wallet_id,
        :period_start,
        :period_end,
        :cpu_hours,
        :ram_hours,
        :storage_hours,
        :credits,
        :credit_transaction_id,
        :idempotency_key
      ]
    ]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via([:wallet, :organization, :members])
    end

    policy action_type(:create) do
      forbid_if always()
    end
  end

  validations do
    validate present(:pod_id), on: :create, message: "is required"
    validate present(:wallet_id), on: :create, message: "is required"
    validate present(:period_start), on: :create, message: "is required"
    validate present(:period_end), on: :create, message: "is required"
    validate present(:credits), on: :create, message: "is required"

    validate compare(:credits, greater_than: 0),
      on: :create,
      message: "must be greater than zero"
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :period_start, :utc_datetime_usec do
      allow_nil? false
      public? true
    end

    attribute :period_end, :utc_datetime_usec do
      allow_nil? false
      public? true
    end

    attribute :cpu_hours, :decimal do
      allow_nil? false
      public? true
    end

    attribute :ram_hours, :decimal do
      allow_nil? false
      public? true
    end

    attribute :storage_hours, :decimal do
      allow_nil? false
      public? true
    end

    attribute :credits, :integer do
      allow_nil? false
      public? true
    end

    attribute :idempotency_key, :string do
      allow_nil? true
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
    belongs_to :pod, FluxVale.Infrastructure.Pod do
      # allow_nil? true so retained records survive a pod deletion (the
      # on_delete: :nilify FK sets this to nil). New records still require a pod
      # via the `validate present(:pod_id)` on :create. (fluxvale-h0l)
      allow_nil? true
      public? true
    end

    belongs_to :wallet, FluxVale.Billing.Wallet do
      allow_nil? false
      public? true
    end

    belongs_to :credit_transaction, FluxVale.Billing.CreditTransaction do
      allow_nil? true
      public? true
    end
  end

  identities do
    identity :unique_idempotency, [:wallet_id, :idempotency_key]
  end
end
