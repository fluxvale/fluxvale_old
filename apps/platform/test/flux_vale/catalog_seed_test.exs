defmodule FluxVale.CatalogSeedTest do
  @moduledoc """
  Tests for the catalog seed flow (`FluxVale.Seeds.seed_catalog!/0`).

  Covers correctness (the right records appear with the right shape) and
  idempotency (running the seed twice produces no duplicates). These tests
  run against a sandboxed DB and exercise the actual seed helpers, not a
  fixture copy, so any drift between the seed module and the Catalog
  resources is caught here.

  Idempotency assertions query by slug/version rather than counting all
  rows, so they remain valid as the catalog grows and as the shared test
  DB accumulates state from other suites.
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Catalog.App
  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Catalog.Category
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Seeds

  describe "seed_catalog!/0" do
    test "creates the media category with the expected fields" do
      assert :ok == Seeds.seed_catalog!()

      category = Category.get_by_slug!("media", authorize?: false)

      assert category.name == "Media & Entertainment"
      assert category.description =~ "media servers"
    end

    test "creates the Kavita app linked to the media category" do
      assert :ok == Seeds.seed_catalog!()

      category = Category.get_by_slug!("media", authorize?: false)
      app = App.get_by_slug!("kavita", authorize?: false)

      assert app.name == "Kavita"
      assert app.category_id == category.id
      assert app.tagline =~ "digital library"
      assert app.source_url == "https://github.com/Kareadita/Kavita"
      assert app.docs_url == "https://wiki.kavitareader.com"
    end

    test "creates the Kavita 0.9.0.2 AppVersion with deploy defaults" do
      assert :ok == Seeds.seed_catalog!()

      app = App.get_by_slug!("kavita", authorize?: false)
      loaded_app = Ash.load!(app, [:app_versions], authorize?: false)

      assert length(loaded_app.app_versions) == 1

      version = hd(loaded_app.app_versions)
      assert version.version == "0.9.0.2"
      assert version.image == "kareadita/kavita:0.9.0.2"
      assert version.port == 5000
      assert version.default_env_vars == %{}
      assert Decimal.equal?(version.default_cpu_cores, Decimal.new("0.5"))
      assert version.default_memory_mb == 512
      assert version.default_storage_gb == 5
      assert version.published_at == ~U[2026-05-14 14:04:05.000000Z]
    end

    test "exercises the create branches when catalog is empty" do
      # The persistent test DB already has kavita from `db.setup` running
      # seeds. Tear down all catalog rows within this sandbox so the
      # create branches in seed_category!/seed_app!/seed_app_version! fire.
      destroy_catalog!()

      assert :ok == Seeds.seed_catalog!()

      # If the create branches executed, the records exist with the seed data.
      assert Category.get_by_slug!("media", authorize?: false).name == "Media & Entertainment"

      app = App.get_by_slug!("kavita", authorize?: false)
      loaded_app = Ash.load!(app, [:app_versions], authorize?: false)
      assert hd(loaded_app.app_versions).image == "kareadita/kavita:0.9.0.2"
    end
  end

  describe "seed_catalog!/0 idempotency" do
    test "running twice produces no duplicate kavita records" do
      assert :ok == Seeds.seed_catalog!()
      assert :ok == Seeds.seed_catalog!()

      # Query by slug/version so the assertions stay valid as the catalog
      # grows and as the shared test DB accumulates state from other suites.
      assert Category.get_by_slug!("media", authorize?: false).slug == "media"
      assert App.get_by_slug!("kavita", authorize?: false).slug == "kavita"

      loaded_app =
        "kavita"
        |> App.get_by_slug!(authorize?: false)
        |> Ash.load!([:app_versions], authorize?: false)

      assert length(loaded_app.app_versions) == 1
      assert hd(loaded_app.app_versions).version == "0.9.0.2"
    end

    test "preserves the original published_at across re-runs (does not reset)" do
      assert :ok == Seeds.seed_catalog!()

      original =
        "kavita"
        |> App.get_by_slug!(authorize?: false)
        |> Ash.load!([:app_versions], authorize?: false)
        |> Map.get(:app_versions)
        |> hd()
        |> Map.get(:published_at)

      assert :ok == Seeds.seed_catalog!()

      rerun =
        "kavita"
        |> App.get_by_slug!(authorize?: false)
        |> Ash.load!([:app_versions], authorize?: false)
        |> Map.get(:app_versions)
        |> hd()
        |> Map.get(:published_at)

      assert rerun == original
    end
  end

  describe "run/0" do
    test "runs both the cluster seed and the catalog seed without error" do
      assert :ok == Seeds.run()

      # Catalog side effect
      assert App.get_by_slug!("kavita", authorize?: false).slug == "kavita"
    end
  end

  describe "seed_local_dev_cluster!/0" do
    test "creates the local-dev cluster when it does not exist" do
      # The persistent test DB already has local-dev from `db.setup` running
      # seeds. Destroy it within this sandbox so the create branch fires.
      [authorize?: false]
      |> Cluster.read!()
      |> Enum.each(&Cluster.destroy!(&1, authorize?: false))

      cluster = Seeds.seed_local_dev_cluster!()

      assert cluster.slug == "local-dev"
      assert cluster.name == "Local Development"
      assert cluster.provider == :kind
    end
  end

  # Destroys all catalog rows in the current sandbox in FK-safe order
  # (AppVersion -> App -> Category). Used by tests that need to exercise
  # the create branches of the seed helpers, which otherwise see the
  # persistent test DB's seed data from `db.setup`.
  defp destroy_catalog! do
    [authorize?: false]
    |> AppVersion.read!()
    |> Enum.each(&AppVersion.destroy!(&1, authorize?: false))

    [authorize?: false]
    |> App.read!()
    |> Enum.each(&App.destroy!(&1, authorize?: false))

    [authorize?: false]
    |> Category.read!()
    |> Enum.each(&Category.destroy!(&1, authorize?: false))
  end
end
