defmodule FluxVale.Infrastructure do
  @moduledoc """
  Infrastructure domain for cluster and workload management.
  """
  use Ash.Domain,
    extensions: [AshJsonApi.Domain],
    otp_app: :flux_vale

  resources do
    resource FluxVale.Infrastructure.Cluster
    resource FluxVale.Infrastructure.Pod
  end
end
