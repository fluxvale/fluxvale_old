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

  @doc """
  Runs all seeds in dependency order. Idempotent — safe to call repeatedly.

  Called from `priv/repo/seeds.exs`. Individual `seed_*!` functions are
  exposed for tests and partial re-seeds.
  """
  @spec run :: :ok
  def run do
    seed_local_dev_cluster!()
    seed_catalog!()
    :ok
  end

  @doc "Seeds the local-dev Cluster if missing. No-op if it already exists."
  @spec seed_local_dev_cluster! :: Cluster.t()
  def seed_local_dev_cluster! do
    case Cluster.get_by_slug("local-dev", authorize?: false) do
      {:ok, cluster} ->
        cluster

      {:error, _not_found} ->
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
  end

  @doc """
  Seeds catalog Categories, Apps, and AppVersions. Idempotent.

  Currently seeds:
    * Category: `media` (Media & Entertainment)
    * App: `kavita` (Kavita — ebook/manga/comics server)
    * AppVersion: Kavita `0.9.0.2` (current stable as of 2026-06-21)
  """
  @spec seed_catalog! :: :ok
  def seed_catalog! do
    media = seed_category!(media_category_attrs())
    kavita = seed_app!(kavita_app_attrs(media.id))
    seed_app_version!(kavita_version_attrs(kavita.id))

    :ok
  end

  # --- Catalog seed data ----------------------------------------------------

  defp media_category_attrs do
    %{
      name: "Media & Entertainment",
      slug: "media",
      description: "Self-hosted media servers for streaming, reading, and browsing your library."
    }
  end

  defp kavita_app_attrs(category_id) do
    %{
      name: "Kavita",
      slug: "kavita",
      tagline: "Self-hosted digital library for ebooks, manga, and comics",
      description: """
      Kavita is a fast, cross-platform reading server for your digital library.
      Built for ebooks, manga, comics, and PDFs with a polished web reader,
      user management, OIDC SSO, and OPDS support.
      """,
      icon_url: "https://raw.githubusercontent.com/Kareadita/Kavita/develop/Logo/kavita.svg",
      source_url: "https://github.com/Kareadita/Kavita",
      docs_url: "https://wiki.kavitareader.com",
      category_id: category_id
    }
  end

  defp kavita_version_attrs(app_id) do
    %{
      app_id: app_id,
      version: "0.9.0.2",
      image: "kareadita/kavita:0.9.0.2",
      port: 5000,
      default_env_vars: %{},
      default_cpu_cores: Decimal.new("0.5"),
      default_memory_mb: 512,
      default_storage_gb: 5,
      release_notes: """
      Initial catalog entry. Current stable release (May 2026).

      Addresses CVE-2026-47202 — all users should run this version or later.

      Upstream changelog: https://github.com/Kareadita/Kavita/releases/tag/v0.9.0.2
      """,
      published_at: ~U[2026-05-14 14:04:05Z]
    }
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
    # existing row; create only when none exists.
    import Ash.Query

    existing =
      AppVersion
      |> filter(app_id == ^attrs.app_id and version == ^attrs.version)
      |> Ash.read!(authorize?: false)

    case existing do
      [version] ->
        version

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
end
