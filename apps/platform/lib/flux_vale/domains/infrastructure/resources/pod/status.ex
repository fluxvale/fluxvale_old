defmodule FluxVale.Infrastructure.Pod.Status do
  @moduledoc "Pod lifecycle status values."
  use Ash.Type.Enum,
    values: [:pending, :deploying, :starting, :running, :stopped, :error, :deleting]
end
