defmodule FluxVale.Billing.Validations.SignMatchesType do
  @moduledoc """
  Defense-in-depth: a CreditTransaction's signed `amount` must agree with its
  `type` — `:credit` postings carry a positive amount, `:uncredit` postings a
  negative one.

  The `FluxVale.Billing.post/5` domain function computes the signed amount from
  the caller's type + magnitude, so this should always hold in practice. This
  validation guards the resource directly: a future caller that constructs a
  CreditTransaction with a mismatched sign/type is rejected before insert, so a
  ledger entry can never record a `:credit` that secretly subtracts (or vice
  versa).
  """

  use Ash.Resource.Validation

  alias Ash.Resource.Validation

  @impl Validation
  def init(_opts), do: {:ok, []}

  @impl Validation
  def validate(changeset, _opts, _context) do
    amount = Ash.Changeset.get_attribute(changeset, :amount)
    type = Ash.Changeset.get_attribute(changeset, :type)

    cond do
      is_nil(amount) or is_nil(type) ->
        :ok

      type == :credit and amount > 0 ->
        :ok

      type == :uncredit and amount < 0 ->
        :ok

      true ->
        {:error,
         field: :amount, message: "sign must match type (:credit needs a positive amount, :uncredit a negative one)"}
    end
  end

  @impl Validation
  def atomic?, do: false

  @impl Validation
  def describe(_opts) do
    [message: "amount sign must match type", vars: []]
  end
end
