defmodule FluxVale.Infrastructure.Domain.ValidatePodOwnership do
  @moduledoc """
  Validates that the pod referenced by a domain creation belongs to the actor.

  Prevents cross-tenant domain creation — without this, any authenticated user
  could attach a domain to another user's pod (consuming the one-domain-per-pod
  slot and enabling K8s resource injection via the verify action).
  """

  use Ash.Resource.Validation

  alias Ash.Resource.Validation
  alias FluxVale.Infrastructure.Pod

  @impl Validation
  def validate(changeset, _opts, context) do
    pod_id = Ash.Changeset.get_attribute(changeset, :pod_id)
    actor = context.actor

    if is_nil(pod_id) or is_nil(actor) do
      :ok
    else
      case Pod.get_by_id(pod_id, actor: actor) do
        {:ok, _pod} -> :ok
        {:error, _error} -> {:error, field: :pod_id, message: "not found"}
      end
    end
  end

  @impl Validation
  def atomic?, do: false
end
