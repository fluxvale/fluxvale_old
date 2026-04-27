defmodule FluxVale.Infrastructure.Cluster.Provider do
  @moduledoc "Kubernetes cluster provider types."
  use Ash.Type.Enum, values: [:kind, :digitalocean, :hetzner]
end
