# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     FluxVale.Repo.insert!(%FluxVale.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias FluxVale.Infrastructure.Cluster

# Ash.Seed.seed!/2 with upsert_identity does not work here because Ash validates
# ALL identities before reaching the DB upsert — the unique_name constraint fails
# even when upsert_identity is set to :unique_slug. The get-or-create pattern is
# the reliable idempotent approach.
#
# NOTE: authorize?: false is used here because seeding runs without a user session.
# This is intentional - seed data should be created without authorization checks.
case Cluster.get_by_slug("local-dev", authorize?: false) do
  {:ok, _cluster} ->
    :ok

  {:error, _} ->
    Cluster.create!(
      %{
        name: "Local Development",
        slug: "local-dev",
        provider: :kind,
        region: "local",
        environment: :local,
        api_endpoint: "https://127.0.0.1",
        kubeconfig_path: ".kube/fluxvale-dev-kubeconfig.yaml"
      },
      authorize?: false
    )
end
