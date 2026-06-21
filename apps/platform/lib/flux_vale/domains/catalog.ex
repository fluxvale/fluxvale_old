defmodule FluxVale.Catalog do
  @moduledoc """
  Catalog domain for browsable, deployable applications.

  Exposes Categories, Apps, and AppVersions that users browse to one-click
  deploy an application (an AppVersion seeds an Infrastructure.Pod with its
  image, port, env vars, and resource defaults).
  """
  use Ash.Domain,
    extensions: [AshJsonApi.Domain],
    otp_app: :flux_vale

  json_api do
    authorize? true
  end

  resources do
    resource FluxVale.Catalog.Category
    resource FluxVale.Catalog.App
    resource FluxVale.Catalog.AppVersion
  end
end
