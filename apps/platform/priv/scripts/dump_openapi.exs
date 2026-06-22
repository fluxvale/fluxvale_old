# Renders the AshJsonApi OpenAPI spec to stdout without a running server or database.
# Used by the openapi-diff CI workflow and for local spec inspection.
#
# Usage: mix run --no-start priv/scripts/dump_openapi.exs

spec = FluxValeWeb.AshJsonApiRouter.spec()
IO.write(Jason.encode!(spec, pretty: true))
