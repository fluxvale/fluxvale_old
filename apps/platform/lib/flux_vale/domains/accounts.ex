defmodule FluxVale.Accounts do
  @moduledoc """
  Accounts domain for organizations and memberships.

  An Organization is the ownership entity for platform resources (wallets, and
  eventually pods/apps). Every user gets a default Organization created at
  signup (see fluxvale-ge3.2). Users are linked to organizations through
  Memberships, which is the access model policies resolve against.

  This domain intentionally has no JSON:API exposure yet — it is a backend
  model. Routes/types will be added when a consumer (an orgs listing endpoint or
  the billing frontend) needs them.
  """
  use Ash.Domain,
    otp_app: :flux_vale

  resources do
    resource FluxVale.Accounts.Organization
    resource FluxVale.Accounts.Membership
  end
end
