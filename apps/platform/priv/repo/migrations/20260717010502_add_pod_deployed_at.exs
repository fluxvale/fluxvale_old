defmodule FluxVale.Repo.Migrations.AddPodDeployedAt do
  @moduledoc """
  Adds the `deployed_at` timestamp to pods.

  Records when the deploy action fired (status → :deploying). The pod status
  reconciler (fluxvale-ozu.4) uses it as the staleness signal for stuck-:deploying
  detection — `updated_at` is unsuitable because every reconcile run bumps it.

  Note: Ash codegen also emitted `modify ... null: true` for cluster_id/port/image.
  That is the known pods derived-field snapshot drift (see apps/platform/AGENTS.md
  "The pods nullable drift recurs on EVERY ash.codegen run") and is intentionally
  discarded here to preserve the NOT NULL guardrails.
  """

  use Ecto.Migration

  def up do
    alter table(:pods) do
      add :deployed_at, :utc_datetime_usec
    end
  end

  def down do
    alter table(:pods) do
      remove :deployed_at
    end
  end
end
