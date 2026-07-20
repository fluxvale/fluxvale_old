defmodule FluxVale.Infrastructure.Pod.SettleUsage do
  @moduledoc """
  Change for the Pod's `:settle_usage` action, run by the AshOban trigger.

  Calls `FluxVale.Billing.settle_pod/1` to deduct usage accrued since
  `:running_since`, then advances `:running_since` to the returned period end so
  the next settlement begins where this one ended. `settle_pod/1`'s deduction
  and this `running_since` advance commit atomically together (the deduction's
  writes run inside this action's transaction), so a failed commit leaves no
  deducted charges and no advanced anchor — the Oban retry re-settles the same
  interval without double-charging.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias FluxVale.Billing

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    pod = changeset.data

    case Billing.settle_pod(pod) do
      {:ok, %{period_end: period_end}} ->
        Changeset.change_attribute(changeset, :running_since, period_end)

      {:ok, :noop} ->
        changeset

      {:error, error} ->
        Changeset.add_error(changeset, error)
    end
  end
end
