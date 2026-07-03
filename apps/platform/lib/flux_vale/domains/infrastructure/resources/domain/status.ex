defmodule FluxVale.Infrastructure.Domain.Status do
  @moduledoc """
  Custom domain lifecycle status values.

  Flow: `pending` → `verified` → `active`, with `error` reachable from any state.

  - `pending`  — created, CNAME not yet validated (or pointing elsewhere)
  - `verified` — DNS resolves to the cluster ingress; Certificate CRD requested
  - `active`   — TLS certificate issued and serving (set by reconciliation, post-i2q.4)
  - `error`    — verification or issuance failed
  """
  use Ash.Type.Enum, values: [:pending, :verified, :active, :error]
end
