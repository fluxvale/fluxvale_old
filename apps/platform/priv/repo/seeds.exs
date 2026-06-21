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

alias FluxVale.Catalog.App
alias FluxVale.Catalog.AppVersion
alias FluxVale.Catalog.Category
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

# Catalog seed — the first dogfooded app (Forgejo). Ties into fluxvale-br3.
# Get-or-create pattern (see note above); authorize?: false for seed data.
dev_tools_category =
  case Category.get_by_slug("developer-tools", authorize?: false) do
    {:ok, category} ->
      category

    {:error, _} ->
      Category.create!(
        %{
          name: "Developer Tools",
          slug: "developer-tools",
          description: "Self-hosted development and collaboration tools."
        },
        authorize?: false
      )
  end

forgejo_app =
  case App.get_by_slug("forgejo", authorize?: false) do
    {:ok, app} ->
      app

    {:error, _} ->
      App.create!(
        %{
          name: "Forgejo",
          slug: "forgejo",
          tagline: "Self-hosted Git code hosting with CI and project management.",
          description:
            "Forgejo is a self-hosted, open-source Git forge with code hosting, pull requests, CI runners, and project management.",
          source_url: "https://forgejo.org",
          docs_url: "https://forgejo.org/docs/latest/",
          category_id: dev_tools_category.id
        },
        authorize?: false
      )
  end

# Seed only the latest version if none exists yet.
case [authorize?: false] |> AppVersion.read!() |> Enum.filter(&(&1.app_id == forgejo_app.id)) do
  [_ | _] ->
    :ok

  [] ->
    AppVersion.create!(
      %{
        app_id: forgejo_app.id,
        version: "10",
        image: "codeberg.org/forgejo/forgejo:10",
        port: 3000,
        default_storage_gb: 5,
        default_env_vars: %{},
        published_at: DateTime.truncate(DateTime.utc_now(), :second),
        release_notes: "Initial seeded version."
      },
      authorize?: false
    )
end
