defmodule FluxVale.Infrastructure.Cluster.Environment do
  @moduledoc "Cluster environment types."
  use Ash.Type.Enum, values: [:local, :staging, :production]
end
