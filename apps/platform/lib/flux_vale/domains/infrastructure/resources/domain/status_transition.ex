defmodule FluxVale.Infrastructure.Domain.StatusTransition do
  @moduledoc """
  Validation for Domain status state machine transitions.

  Enforces valid lifecycle transitions:
  - pending  -> :verified, :error   (CNAME check passes or fails)
  - verified -> :active, :error     (cert reconciliation, or failure)
  - active   -> :error              (cert revoked / ingress gone)
  - error    -> :pending            (retry after user fixes DNS)

  Note: :error can be transitioned to from any state (failure recovery).
  """

  use Ash.Resource.Validation

  alias Ash.Changeset
  alias Ash.Resource.Validation

  @valid_transitions %{
    pending: [:verified, :error],
    verified: [:active, :error],
    active: [:error],
    error: [:pending]
  }

  @impl Validation
  def init(_opts), do: {:ok, []}

  @impl Validation
  def validate(changeset, _opts, _context) do
    old_status = changeset.data.status
    new_status = Changeset.get_attribute(changeset, :status)

    cond do
      is_nil(new_status) ->
        :ok

      new_status == :error ->
        :ok

      # Self-transition: same state, updated metadata (e.g. status_message).
      # This lets :verify update the CNAME-instructions message without
      # changing status when DNS doesn't match yet.
      new_status == old_status ->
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
