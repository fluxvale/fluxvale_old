defmodule FluxVale.Billing do
  @moduledoc """
  Billing domain for credit-based billing.

  An Organization owns a `Wallet` (its credit balance). Credits move as
  immutable `CreditTransaction` ledger entries — a signed `amount` (positive for
  `:credit`, negative for `:uncredit`), a `type` discriminator, and a `reason`
  (the funding dimension: where credits came from / went to). The wallet's
  balance is a live `sum` over its ledger, so it never drifts.

  This domain intentionally has **no JSON:API exposure** — it is a backend model.
  Routes and frontend types land when a consumer (the billing frontend, `bzf.7`)
  needs them. Keeping these resources out of the `Catalog`/`Infrastructure`
  reachability graph means they do not appear in the OpenAPI spec and produce no
  `types.ts` churn.

  The public operations (wallet provisioning, ledger posting, balance reads) are
  implemented in `FluxVale.Billing.Operations` and exposed here as `defdelegate`s,
  so the domain module stays a clean interface. System operations run with
  `authorize?: false`; actors may read their own org's wallet and transactions,
  but only the billing machinery posts credits or provisions wallets.
  """

  use Ash.Domain,
    otp_app: :flux_vale

  alias FluxVale.Billing.CreditTransaction
  alias FluxVale.Billing.Operations
  alias FluxVale.Billing.UsageRecord
  alias FluxVale.Billing.Wallet

  resources do
    resource Wallet
    resource CreditTransaction
    resource UsageRecord
  end

  defdelegate ensure_wallet(org), to: Operations
  defdelegate ensure_wallet!(org), to: Operations
  defdelegate post(wallet, type, amount, reason, opts \\ []), to: Operations
  defdelegate balance(wallet), to: Operations
  defdelegate grant_welcome_credits(org), to: Operations
  defdelegate settle_pod(pod), to: Operations
  defdelegate usage_for(pod, period_start, period_end), to: Operations
end
