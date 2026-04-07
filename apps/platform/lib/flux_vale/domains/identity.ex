defmodule FluxVale.Identity do
  @moduledoc """
  Identity domain for user management and authentication.
  """
  use Ash.Domain,
    extensions: [AshJsonApi.Domain],
    otp_app: :flux_vale

  resources do
    resource FluxVale.Identity.Token
    resource FluxVale.Identity.User
  end
end
