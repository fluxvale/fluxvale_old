defmodule FluxVale.Infrastructure.Pod.SetRunningSince do
  @moduledoc """
  Maintains the Pod's metering anchors on status transitions.

  - Entering `:running` (from any non-running state): set `running_since` to
    now (start of a CPU/RAM billable interval) and set `storage_metering_since`
    to now **only if it is nil** — i.e. the first ever deploy. On a restart from
    stopped, `storage_metering_since` is non-nil and left intact so storage
    billing continues unbroken across the stop.
  - Leaving `:running` (`→ stopped | error | pending`): best-effort settle the
    final partial interval via `FluxVale.Billing.settle_pod/1`, then clear
    `running_since` (CPU/RAM billing stops) but **advance**
    `storage_metering_since` to the settled period end (the PVC persists and
    keeps accruing storage cost while stopped). A settlement failure does
    **not** block the transition — the periodic trigger has already settled up
    to the last tick, so the lost final interval is small. Used on the
    `:update_status` action. See fluxvale-06h.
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
        enter_running(changeset)

      old_status == :running and new_status != :running ->
        leave_running(changeset)

      true ->
        changeset
    end
  end

  # Entering :running: start a fresh CPU/RAM interval, and seed the storage
  # anchor on the pod's first ever deploy. On restart the storage anchor is
  # already set and must persist so storage metering spans the stop.
  defp enter_running(changeset) do
    now = DateTime.utc_now()
    changeset = Changeset.change_attribute(changeset, :running_since, now)

    if is_nil(changeset.data.storage_metering_since),
      do: Changeset.change_attribute(changeset, :storage_metering_since, now),
      else: changeset
  end

  # Leaving :running: clear running_since (CPU/RAM billing stops) and advance
  # storage_metering_since to the settled period end so storage keeps billing
  # while stopped. A failed/noop settle leaves the storage anchor untouched.
  defp leave_running(changeset) do
    changeset = Changeset.change_attribute(changeset, :running_since, nil)
    advance_to = storage_advance_on_stop(changeset.data)

    if advance_to,
      do: Changeset.change_attribute(changeset, :storage_metering_since, advance_to),
      else: changeset
  end

  defp storage_advance_on_stop(pod) do
    # settle_pod/1's only bang call is Repo.query! (the advisory lock); we
    # rescue (in settle_final_interval) so any transient billing failure can
    # never block the user's stop/error transition. A lost interval is logged.
    case settle_final_interval(pod) do
      {:ok, %{period_end: period_end, settled_anchors: anchors}} ->
        if :storage_metering_since in anchors, do: period_end

      _settle_noop_or_error ->
        nil
    end
  end

  defp settle_final_interval(pod) do
    Billing.settle_pod(pod)
  rescue
    # coveralls-ignore-start - covers settle_pod's Repo.query! (advisory lock)
    # raising on connection/lock-acquisition failures; ensures a billing failure
    # can never block a user's stop/error transition.
    e ->
      Logger.error("settle_pod raised on pod #{pod.id} stop; final interval lost: #{Exception.message(e)}")

      {:error, :rescued}

      # coveralls-ignore-stop
  end
end
