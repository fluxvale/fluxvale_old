defmodule FluxVale.Infrastructure.Cluster.Status do
  @moduledoc "Cluster status values."
  use Ash.Type.Enum, values: [:active, :draining, :offline]
end
