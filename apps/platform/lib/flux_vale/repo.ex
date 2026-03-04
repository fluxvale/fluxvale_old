defmodule FluxVale.Repo do
  use Ecto.Repo,
    otp_app: :flux_vale,
    adapter: Ecto.Adapters.Postgres
end
