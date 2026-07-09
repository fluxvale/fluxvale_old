defmodule FluxVale.Billing.CreditTransaction do
  @moduledoc """
  Immutable ledger entry for a Wallet's credit balance.

  Each posting carries a signed `amount` (positive = `:credit` adds to the
  wallet, negative = `:uncredit` removes), a `type` discriminator that must agree
  with the amount's sign, a `reason` (the funding dimension — where credits came
  from / went to), and an optional `idempotency_key` that, when present, is
  unique per wallet so a repeated post (e.g. a retried webhook) cannot
  double-count.

  The ledger is append-only: only `:read` and `:create` actions exist — there is
  no update or destroy. Actors may read transactions for their own org's wallet;
  posting is a system operation (run with `authorize?: false`) performed by the
  billing machinery (`FluxVale.Billing.post/5`).
  """

  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Billing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Billing.CreditTransaction.Reason
  alias FluxVale.Billing.CreditTransaction.Type
  alias FluxVale.Billing.Validations.SignMatchesType

  postgres do
    table "billing_credit_transactions"
    repo FluxVale.Repo

    # Database-level mirror of the SignMatchesType validation: the signed amount
    # must agree with the type even if a row is written outside Ash (direct SQL).
    # Defense-in-depth for the financial ledger's core invariant.
    check_constraints do
      check_constraint :amount, "amount_sign_matches_type",
        check: "(type = 'credit' AND amount > 0) OR (type = 'uncredit' AND amount < 0)",
        message: "sign must match type"
    end
  end

  code_interface do
    domain FluxVale.Billing
    define :read
    define :get_by_id, args: [:id]
    define :create
  end

  actions do
    defaults [:read, create: [:wallet_id, :amount, :type, :reason, :idempotency_key]]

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
    validate present(:amount),
      on: :create,
      message: "is required"

    validate present(:type),
      on: :create,
      message: "is required"

    validate present(:reason),
      on: :create,
      message: "is required"

    validate {SignMatchesType, []}, on: :create
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :amount, :integer do
      allow_nil? false
      public? true
    end

    attribute :type, Type do
      allow_nil? false
      public? true
    end

    attribute :reason, Reason do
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
    belongs_to :wallet, FluxVale.Billing.Wallet do
      allow_nil? false
      public? true
    end
  end

  identities do
    identity :unique_idempotency, [:wallet_id, :idempotency_key]
  end
end
