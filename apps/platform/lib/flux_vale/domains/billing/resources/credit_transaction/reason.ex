defmodule FluxVale.Billing.CreditTransaction.Reason do
  @moduledoc """
  Funding dimension for a credit transaction — the source/sink of the credits.

  This is what makes the ledger internally consistent the way double-entry is:
  every posting records where credits came from (issuance) or went to
  (consumption), so credits can't appear from nowhere and the books are
  reconcilable.

  - `:welcome` — welcome credits granted at signup (`bzf.2`).
  - `:purchase` — credits bought via a payment gateway (`bzf.3`).
  - `:usage` — credits consumed by resource metering (`bzf.4`).
  - `:refund` — credit returned or reclaimed.
  - `:adjustment` — manual/operational correction.
  """
  use Ash.Type.Enum, values: [:welcome, :purchase, :usage, :refund, :adjustment]
end
