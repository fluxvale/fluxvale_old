defmodule FluxValeWeb.AshJsonApiRouter do
  @moduledoc """
  JSON:API router for Ash resources.

  This router provides JSON:API endpoints and OpenAPI specification
  for all registered Ash domains.
  """
  use AshJsonApi.Router,
    domains: [FluxVale.Infrastructure, FluxVale.Catalog],
    open_api: "/open_api"
end
