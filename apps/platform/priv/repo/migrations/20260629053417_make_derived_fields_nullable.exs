defmodule FluxVale.Repo.Migrations.MakeDerivedFieldsNullable do
  @moduledoc """
  No-op migration: Ash resource attributes changed to allow_nil? true, but
  the DB NOT NULL constraints are intentionally kept as a guardrail.

  The Ash-level allow_nil? change removes auto-generated changeset validations
  that fired before change modules could derive the values. Explicit
  present(:field) validations were added to the create action instead,
  running AFTER the changes.

  The DB NOT NULL constraints provide the final safety net — if a change
  module fails to set a value, the INSERT is rejected at the DB level.
  """

  use Ecto.Migration

  def up do
    # Intentional no-op — keep DB NOT NULL constraints
  end

  def down do
    # Intentional no-op
  end
end
