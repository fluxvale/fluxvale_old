defmodule FluxVale.Identity do
  @moduledoc """
  Identity domain for user management and authentication.

  The public operations are implemented in `FluxVale.Identity.Operations` and
  exposed here as `defdelegate`s, so the domain module stays a clean interface.
  """

  use Ash.Domain,
    otp_app: :flux_vale

  alias FluxVale.Identity.Operations

  resources do
    resource FluxVale.Identity.Token
    resource FluxVale.Identity.User
  end

  defdelegate prune_expired_tokens(opts \\ []), to: Operations
end
