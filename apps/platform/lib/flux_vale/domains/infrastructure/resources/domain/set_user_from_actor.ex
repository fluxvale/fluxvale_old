defmodule FluxVale.Infrastructure.Domain.SetUserFromActor do
  @moduledoc """
  Sets the user_id attribute from the actor (current user) if present.

  This change is used on the create action to ensure domains are owned by the
  authenticated user, not based on user input. When an actor is present (API
  calls), it overrides any user_id in the attributes. When no actor is present
  (code_interface calls from tests), the caller-provided user_id is used.
  """

  use Ash.Resource.Change

  @impl Ash.Resource.Change
  def change(changeset, _opts, context) do
    case context.actor do
      nil -> changeset
      %{id: user_id} -> Ash.Changeset.force_change_attribute(changeset, :user_id, user_id)
    end
  end
end
