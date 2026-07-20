defmodule FluxVale.Infrastructure.Pod.SetRunningSince do
  @moduledoc """
  Maintains the Pod's `:running_since` metering anchor on status transitions.

  - Entering `:running` (from any non-running state): set `running_since` to
    now, marking the start of a billable interval.
  - Leaving `:running` (`→ stopped | error | pending`): best-effort settle the
    final partial interval via `FluxVale.Billing.settle_pod/1`, then clear
    `running_since`. A settlement failure does **not** block the transition —
    the periodic trigger has already settled up to the last tick, so the lost
    final interval is small. Used on the `:update_status` action.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias FluxVale.Billing

  require Logger

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    old_status = changeset.data.status
    new_status = Changeset.get_attribute(changeset, :status)

    cond do
      # coveralls-ignore-start - defensive: unreachable; get_attribute returns
      # the data's non-nil status, so new_status is never nil in practice.
      is_nil(new_status) ->
        changeset

      # coveralls-ignore-stop

      new_status == :running and old_status != :running ->
        Changeset.change_attribute(changeset, :running_since, DateTime.utc_now())

      old_status == :running and new_status != :running ->
        # Best-effort settle of the final interval. settle_pod/1's only bang
        # call is Repo.query! (the advisory lock); we rescue so any transient
        # billing failure (lock acquisition, DB error) can never block the
        # user's stop/error transition. A lost interval is logged so operators
        # can reconcile it.
        settle_final_interval(changeset.data)
        Changeset.change_attribute(changeset, :running_since, nil)

      true ->
        changeset
    end
  end

  defp settle_final_interval(pod) do
    case Billing.settle_pod(pod) do
      {:ok, _result} ->
        :ok

      {:error, reason} ->
        Logger.warning("settle_pod failed on pod #{pod.id} stop; final interval lost: #{inspect(reason)}")
    end
  rescue
    # coveralls-ignore-start - covers settle_pod's Repo.query! (advisory lock)
    # raising on connection/lock-acquisition failures; ensures a billing failure
    # can never block a user's stop/error transition.
    e ->
      Logger.error("settle_pod raised on pod #{pod.id} stop; final interval lost: #{Exception.message(e)}")

      # coveralls-ignore-stop
  end
end
