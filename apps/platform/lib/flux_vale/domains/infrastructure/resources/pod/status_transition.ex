defmodule FluxVale.Infrastructure.Pod.StatusTransition do
  @moduledoc """
  Validation for Pod status state machine transitions.

  Enforces valid state transitions:
  - pending -> :deploying, :error
  - deploying -> :starting, :error, :pending
  - starting -> :running, :error, :pending
  - running -> :stopped, :error, :pending
  - stopped -> :starting, :error, :pending
  - error -> :deploying, :starting, :pending (retry, recovery, or redeploy)

  The :starting state sits between :deploying (K8s apply accepted) and :running
  (replicas actually ready). The status reconciler (fluxvale-ozu.4) is the only
  writer of :running — it promotes :starting -> :running once readyReplicas match,
  and demotes to :error on crash-loop / failed rollout conditions.

  Note: :error can be transitioned to from any state (failure recovery).
  :deleting can be transitioned to from any state (a pod can always be torn down
  via the async delete flow, fluxvale-h0l).
  :pending transitions support destroy_k8s -> redeploy workflow (including from
  :deploying, so a teardown of an in-flight deploy can reset the pod).
  """
  use Ash.Resource.Validation

  alias Ash.Changeset
  alias Ash.Resource.Validation

  @valid_transitions %{
    pending: [:deploying, :error],
    deploying: [:starting, :error, :pending],
    starting: [:running, :error, :pending],
    running: [:stopped, :error, :pending],
    stopped: [:starting, :error, :pending],
    error: [:deploying, :starting, :pending],
    # :deleting is entered from any state (async teardown, fluxvale-h0l); its only
    # exit on retry exhaustion is :error (via mark_teardown_error, which uses
    # force_change_attribute). A successful teardown hard-deletes the row instead.
    deleting: [:error]
  }

  @impl Validation
  def init(_opts), do: {:ok, []}

  @impl Validation
  def validate(changeset, _opts, _context) do
    old_status = changeset.data.status
    new_status = Changeset.get_attribute(changeset, :status)

    # Allow setting :error from any state (failure recovery)
    # Allow :deleting from any state (async teardown entry point — a pod can
    # always be torn down regardless of its current lifecycle state)
    # Allow nil status (not changing status field)
    cond do
      is_nil(new_status) ->
        :ok

      new_status == :error ->
        :ok

      new_status == :deleting ->
        :ok

      new_status in Map.get(@valid_transitions, old_status, []) ->
        :ok

      true ->
        {:error,
         field: :status, message: "Invalid status transition: cannot transition from #{old_status} to #{new_status}"}
    end
  end

  @impl Validation
  def atomic?, do: false

  @impl Validation
  def describe(_opts) do
    [
      message: "status transitions must follow the state machine",
      vars: []
    ]
  end
end
