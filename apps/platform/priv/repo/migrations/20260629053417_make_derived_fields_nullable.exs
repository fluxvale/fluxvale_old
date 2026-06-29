defmodule FluxVale.Repo.Migrations.MakeDerivedFieldsNullable do
  @moduledoc """
  Makes cluster_id, image, and port nullable in the pods table.

  These fields are derived by change modules (ResolveClusterFromRegion,
  DeriveFromAppVersion) during the create action. Setting allow_nil? true
  at the Ash level removes auto-generated validations that fired before
  the changes could run. Explicit present(:field) validations in the
  action ensure the values are always set before DB insert.
  """

  use Ecto.Migration

  def up do
    alter table(:pods) do
      modify :cluster_id, :uuid, null: true
      modify :port, :bigint, null: true
      modify :image, :text, null: true
    end
  end

  def down do
    alter table(:pods) do
      modify :image, :text, null: false
      modify :port, :bigint, null: false
      modify :cluster_id, :uuid, null: false
    end
  end
end
