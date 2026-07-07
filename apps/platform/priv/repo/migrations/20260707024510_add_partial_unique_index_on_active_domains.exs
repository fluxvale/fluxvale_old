defmodule FluxVale.Repo.Migrations.AddPartialUniqueIndexOnActiveDomains do
  @moduledoc """
  DB-level backstop for the Domain :verify action's uniqueness check
  (fluxvale-i2q.4 PR 2 Step 2).

  A domain name resolves to exactly one target, so it can only be live
  (verified/active) on one pod at a time. Two pods may both hold a :pending
  Domain with the same name (user hasn't configured DNS yet), but once one
  becomes verified or active, no other pod can verify the same name.

  The :verify action checks this at the application layer first (clear error
  before any K8s side effect); this partial unique index is the race-condition
  backstop. Hand-written (not codegen) because AshPostgres does not emit
  partial unique indexes from identities.
  """

  use Ecto.Migration

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    create(
      index(:domains, [:name],
        name: :domains_name_active_unique,
        unique: true,
        where: "status IN ('verified', 'active')"
      )
    )
  end

  def down do
    drop_if_exists(index(:domains, [:name], name: :domains_name_active_unique))
  end
end
