defmodule FluxVale.Infrastructure.Pod.SettleUsage do
  @moduledoc """
  Change for the Pod's `:settle_usage` action, run by the AshOban trigger.

  Calls `FluxVale.Billing.settle_pod/1` to deduct usage accrued since the pod's
  metering anchors (`:running_since` for CPU/RAM, `:storage_metering_since` for
  storage), then advances each settled anchor to the returned period end so the
  next settlement begins where this one ended. `settle_pod/1`'s deduction and
  these anchor advances commit atomically together (the deduction's writes run
  inside this action's transaction), so a failed commit leaves no deducted
  charges and no advanced anchor — the Oban retry re-settles the same interval
  without double-charging. See fluxvale-06h for the two-anchor split.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias FluxVale.Billing

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    pod = changeset.data

    case Billing.settle_pod(pod) do
      {:ok, %{period_end: period_end, settled_anchors: anchors}} ->
        Enum.reduce(anchors, changeset, fn anchor, cs ->
          Changeset.change_attribute(cs, anchor, period_end)
        end)

      {:ok, :noop} ->
        changeset

      {:error, error} ->
        Changeset.add_error(changeset, error)
    end
  end
end
