defmodule FluxVale.Accounts.Membership.Role do
  @moduledoc "Membership role values."
  use Ash.Type.Enum, values: [:owner, :member]
end
