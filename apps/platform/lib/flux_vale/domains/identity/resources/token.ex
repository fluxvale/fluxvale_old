defmodule FluxVale.Identity.Token do
  @moduledoc """
  Token resource for AshAuthentication.

  Stores token records for authentication flows.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Identity,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshAuthentication.TokenResource]

  postgres do
    table "tokens"
    repo FluxVale.Repo
  end
end
