defmodule FluxVale.Infrastructure do
  @moduledoc """
  Infrastructure domain for cluster and workload management.
  """
  use Ash.Domain,
    extensions: [AshJsonApi.Domain],
    otp_app: :flux_vale

  json_api do
    authorize? true
  end

  resources do
    resource FluxVale.Infrastructure.Cluster
    resource FluxVale.Infrastructure.Pod
    resource FluxVale.Infrastructure.Domain
    resource FluxVale.Infrastructure.SftpCredential
  end
end
