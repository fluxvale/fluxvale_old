defmodule FluxVale.Billing.Operations do
  @moduledoc """
  Billing operations: wallet provisioning, ledger posting, and balance reads.

  These are the system-facing entry points the rest of the billing epic calls.
  The `FluxVale.Billing` domain exposes them as `defdelegate`s so it stays a
  clean interface — the orchestration lives here.

  All operations run with `authorize?: false` (mirrors the `Accounts`
  membership-provisioning pattern): actors may read their own org's wallet and
  transactions, but only the billing machinery posts credits or provisions
  wallets.
  """

  alias FluxVale.Accounts.Organization
  alias FluxVale.Billing.CreditTransaction
  alias FluxVale.Billing.Wallet

  require Ash.Query

  ## Wallet provisioning

  @doc """
  Ensures an organization has a wallet, creating one if none exists.

  Idempotent: returns the existing wallet (`{:ok, wallet}`) if the org already
  has one. System operation — runs with `authorize?: false`.
  """
  @spec ensure_wallet(Organization.t()) :: {:ok, Wallet.t()} | {:error, term()}
  def ensure_wallet(%Organization{} = org) do
    case wallet_for_org(org) do
      {:ok, wallet} -> {:ok, wallet}
      :none -> create_wallet(org)
    end
  end

  @doc """
  Bang variant of `ensure_wallet/1`.
  """
  @spec ensure_wallet!(Organization.t()) :: Wallet.t()
  def ensure_wallet!(%Organization{} = org) do
    {:ok, wallet} = ensure_wallet(org)
    wallet
  end

  ## Ledger posting

  @doc """
  Posts a credit or uncredit against a wallet's ledger.

  `type` is `:credit` (adds `amount` to the balance) or `:uncredit` (removes
  `amount`). The `amount` is always treated as a magnitude — its sign is applied
  from `type` — so a caller cannot accidentally invert a posting by passing a
  negative.

  ## Idempotency

  Pass `idempotency_key: "..."` to make the post idempotent: if a transaction
  with that key already exists for the wallet, it is returned unchanged instead
  of double-posting. This is essential for retried payment webhooks (`bzf.3`)
  and idempotent metering (`bzf.4`). A unique `(wallet_id, idempotency_key)`
  identity backs this at the database level, so a truly concurrent duplicate is
  rejected rather than corrupting the ledger. Postings without a key are always
  inserted (e.g. one-off welcome credits).

  System operation — runs with `authorize?: false`.
  """
  @spec post(
          Wallet.t(),
          CreditTransaction.Type.t(),
          pos_integer(),
          CreditTransaction.Reason.t(),
          keyword()
        ) ::
          {:ok, CreditTransaction.t()} | {:error, term()}
  def post(%Wallet{} = wallet, type, amount, reason, opts \\ []) do
    idempotency_key = Keyword.get(opts, :idempotency_key)
    signed = signed_amount(type, amount)

    with :none <- existing_for_key(wallet, idempotency_key) do
      create_transaction(wallet, signed, type, reason, idempotency_key)
    end
  end

  @doc """
  Loads and returns the wallet's current balance (the `sum` of its ledger).

  A wallet with no transactions has a balance of `0`.
  """
  @spec balance(Wallet.t()) :: integer()
  def balance(%Wallet{} = wallet) do
    wallet = Ash.load!(wallet, :balance, authorize?: false)
    wallet.balance || 0
  end

  ## Welcome credits

  @doc """
  Grants the configured welcome-credit amount to an organization's wallet.

  Reads `:welcome_credit_amount` from app env (default 1000). Creates the wallet
  if none exists, then posts a `:credit` / `:welcome` transaction. No
  idempotency key — the caller is responsible for calling this only on
  first-time org creation (enforced by the `created?` flag from
  `Accounts.provision_personal_org/1`).

  System operation — runs with `authorize?: false`.
  """
  @spec grant_welcome_credits(Organization.t()) ::
          {:ok, CreditTransaction.t()} | {:error, term()}
  def grant_welcome_credits(%Organization{} = org) do
    amount = Application.get_env(:flux_vale, :welcome_credit_amount, 1000)
    wallet = ensure_wallet!(org)
    post(wallet, :credit, amount, :welcome)
  end

  ## Internals

  defp signed_amount(:credit, amount), do: abs(amount)
  defp signed_amount(:uncredit, amount), do: -abs(amount)

  defp wallet_for_org(%Organization{} = org) do
    query =
      Wallet
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(organization_id == ^org.id)
      |> Ash.Query.limit(1)

    case Ash.read(query, authorize?: false) do
      {:ok, [wallet | _rest]} -> {:ok, wallet}
      {:ok, []} -> :none
      # coveralls-ignore-next-line - defensive: only triggers on a DB read failure
      {:error, error} -> {:error, error}
    end
  end

  defp create_wallet(%Organization{} = org) do
    Wallet
    |> Ash.Changeset.for_create(:create, %{organization_id: org.id})
    |> Ash.create(authorize?: false)
  end

  # Returns `{:ok, txn}` if an idempotent transaction already exists for the key
  # (idempotent hit), `:none` if none exists or no key was supplied. A concurrent
  # duplicate insert is caught by the unique identity and surfaces as an error
  # (the correct failure mode) rather than double-posting.
  defp existing_for_key(%Wallet{}, nil), do: :none

  defp existing_for_key(%Wallet{} = wallet, key) do
    query =
      CreditTransaction
      |> Ash.Query.for_read(:read, %{})
      |> Ash.Query.filter(wallet_id == ^wallet.id and idempotency_key == ^key)
      |> Ash.Query.limit(1)

    case Ash.read(query, authorize?: false) do
      {:ok, [txn | _rest]} -> {:ok, txn}
      {:ok, []} -> :none
      # coveralls-ignore-next-line - defensive: only triggers on a DB read failure
      {:error, error} -> {:error, error}
    end
  end

  defp create_transaction(%Wallet{} = wallet, amount, type, reason, key) do
    CreditTransaction
    |> Ash.Changeset.for_create(:create, %{
      wallet_id: wallet.id,
      amount: amount,
      type: type,
      reason: reason,
      idempotency_key: key
    })
    |> Ash.create(authorize?: false)
  end
end
