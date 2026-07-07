defmodule FluxVale.Seeds do
  @moduledoc """
  Database seed helpers, callable from `priv/repo/seeds.exs` and tests.

  All functions use the **get-or-create** pattern. `Ash.Seed.seed!/2` with
  `upsert_identity` does not work here because Ash validates ALL identities
  before reaching the DB upsert — the unique-name constraint fails even when
  `upsert_identity` is set to the slug identity. Get-or-create is the
  reliable idempotent approach.

  All calls use `authorize?: false` because seeding runs without a user
  session. This is intentional — seed data must be creatable without
  authorization checks.
  """

  alias FluxVale.Catalog.App
  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Catalog.Category
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Seeds.CatalogData

  @doc """
  Runs all seeds in dependency order. Idempotent — safe to call repeatedly.

  Called from `priv/repo/seeds.exs` and `FluxVale.Release.seed/0`.
  """
  @spec run :: :ok
  def run do
    seed_clusters!()
    seed_catalog!()
    :ok
  end

  @doc """
  Seeds the default EU cluster.

  Uses `kubeconfig_path: nil` so the K8s client auto-discovers the connection:
  in-cluster service account in staging/prod, `KUBECONFIG_PATH` env var in dev.

  The `domain` is read from the `APP_DOMAIN` env var and `ingress_host` from the
  `INGRESS_HOST` env var. On existing clusters, both are updated if they differ
  — this allows the seed to correct nil values on deployments that predate the
  env var. `ingress_host` is the cluster's ingress IP/hostname that user
  custom-domain CNAMEs must resolve to (fluxvale-i2q.4).

  Idempotent — looks up by slug before creating.
  """
  @spec seed_clusters! :: :ok
  def seed_clusters! do
    domain = System.get_env("APP_DOMAIN")
    ingress_host = System.get_env("INGRESS_HOST")

    case Cluster.get_by_slug("eu-default", authorize?: false) do
      {:ok, cluster} ->
        updates =
          %{}
          |> maybe_put(:domain, domain, cluster.domain)
          |> maybe_put(:ingress_host, ingress_host, cluster.ingress_host)

        if updates != %{} do
          Cluster.update!(cluster, updates, authorize?: false)
        end

        :ok

      {:error, _not_found} ->
        Cluster.create!(
          %{
            name: "EU (Default)",
            slug: "eu-default",
            provider: :kind,
            region: "eu",
            environment: :production,
            domain: domain,
            ingress_host: ingress_host,
            api_endpoint: "in-cluster",
            kubeconfig_path: nil
          },
          authorize?: false
        )

        :ok
    end
  end

  @doc """
  Seeds catalog Categories, Apps, and AppVersions from `CatalogData`.

  Idempotent — existing records are looked up by slug (Category, App) or
  app_id + version (AppVersion) and reused. AppVersions are updated with
  the seed attrs when they already exist, so the seed always converges
  to match the data in catalog_data.yaml.
  """
  @spec seed_catalog! :: :ok
  def seed_catalog! do
    for %{category: cat_attrs, apps: apps} <- CatalogData.entries() do
      category = seed_category!(cat_attrs)

      for app_entry <- apps do
        {versions, app_attrs} = Map.pop!(app_entry, :versions)
        app = seed_app!(Map.put(app_attrs, :category_id, category.id))

        for version_attrs <- versions do
          seed_app_version!(Map.put(version_attrs, :app_id, app.id))
        end
      end
    end

    :ok
  end

  # --- Get-or-create helpers ------------------------------------------------

  defp seed_category!(attrs) do
    case Category.get_by_slug(attrs.slug, authorize?: false) do
      {:ok, category} -> category
      {:error, _not_found} -> Category.create!(attrs, authorize?: false)
    end
  end

  defp seed_app!(attrs) do
    case App.get_by_slug(attrs.slug, authorize?: false) do
      {:ok, app} -> app
      {:error, _not_found} -> App.create!(attrs, authorize?: false)
    end
  end

  defp seed_app_version!(attrs) do
    # AppVersion has a unique_version_per_app identity but no slug-based
    # lookup action. Filter the read by app_id + version to detect an
    # existing row; create only when none exists. When the row exists,
    # update it with the seed attrs so the seed stays truly idempotent
    # (running the seed always converges to the seed data).
    import Ash.Query

    existing =
      AppVersion
      |> filter(app_id == ^attrs.app_id and version == ^attrs.version)
      |> Ash.read!(authorize?: false)

    case existing do
      [version] ->
        AppVersion.update!(version, Map.delete(attrs, :app_id), authorize?: false)

      [] ->
        AppVersion.create!(attrs, authorize?: false)

      # coveralls-ignore-start - defensive: unique_version_per_app identity
      # prevents this; only fires on data drift / schema corruption.
      multiples ->
        raise """
        seed_app_version!/1 expected 0 or 1 existing AppVersion rows for
        app_id=#{inspect(attrs.app_id)} version=#{inspect(attrs.version)},
        got #{length(multiples)}. Possible data drift on the unique_version_per_app identity.
        """

        # coveralls-ignore-stop
    end
  end

  # Builds a changeset of only the env-var-backed fields whose value differs
  # from the existing cluster row. Returns an empty map when nothing changed,
  # so the seed skips a no-op Cluster.update! call. nil and unchanged values
  # are folded into one guard to avoid a hard-to-test no-op branch.
  defp maybe_put(updates, _field, new_value, current)
       when is_nil(new_value) or current == new_value,
       do: updates

  defp maybe_put(updates, field, new_value, _current), do: Map.put(updates, field, new_value)
end
