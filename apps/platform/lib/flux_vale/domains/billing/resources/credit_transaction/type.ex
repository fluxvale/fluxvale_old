defmodule FluxVale.Billing.CreditTransaction.Type do
  @moduledoc """
  Credit transaction direction.

  - `:credit` — adds to the wallet balance (issuance: welcome, purchase, refund).
  - `:uncredit` — removes from the wallet balance (consumption: usage, refund).
  """
  use Ash.Type.Enum, values: [:credit, :uncredit]
end
