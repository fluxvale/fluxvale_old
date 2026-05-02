defmodule FluxVale.Infrastructure.Pod.StatusTransition do
  @moduledoc """
  Validation for Pod status state machine transitions.

  Enforces valid state transitions:
  - pending -> :deploying, :error
  - deploying -> :running, :error
  - running -> :stopped, :error, :pending
  - stopped -> :running, :error, :pending
  - error -> :deploying, :pending (for retry or redeploy)

  Note: :error can be transitioned to from any state (failure recovery).
  :pending transitions support destroy_k8s -> redeploy workflow.
  """
  use Ash.Resource.Validation

  alias Ash.Changeset
  alias Ash.Resource.Validation

  @valid_transitions %{
    pending: [:deploying, :error],
    deploying: [:running, :error],
    running: [:stopped, :error, :pending],
    stopped: [:running, :error, :pending],
    error: [:deploying, :pending]
  }

  @impl Validation
  def init(_opts), do: {:ok, []}

  @impl Validation
  def validate(changeset, _opts, _context) do
    old_status = changeset.data.status
    new_status = Changeset.get_attribute(changeset, :status)

    # Allow setting :error from any state (failure recovery)
    # Allow nil status (not changing status field)
    cond do
      is_nil(new_status) ->
        :ok

      new_status == :error ->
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
