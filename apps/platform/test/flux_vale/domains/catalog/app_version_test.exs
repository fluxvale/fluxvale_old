defmodule FluxVale.Catalog.AppVersionTest do
  use FluxVale.DataCase, async: true

  alias Ash.Error.Invalid
  alias FluxVale.Catalog.App
  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Catalog.Category
  alias FluxVale.Identity.User

  defp create_app!(user, slug) do
    category = Category.create!(%{name: "Cat #{slug}", slug: "cat-#{slug}"}, actor: user)

    App.create!(%{name: slug, slug: slug, category_id: category.id}, actor: user)
  end

  describe "create" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "version-test@example.com"})
      app = create_app!(user, "versioned-app")
      {:ok, user: user, app: app}
    end

    test "creates a version with valid attributes", %{user: user, app: app} do
      version =
        AppVersion.create!(
          %{app_id: app.id, version: "1.0", image: "example/app:1.0", port: 8080},
          actor: user
        )

      assert version.version == "1.0"
      assert version.image == "example/app:1.0"
      assert version.port == 8080
      assert version.app_id == app.id
    end

    test "defaults env vars and resources", %{user: user, app: app} do
      version =
        AppVersion.create!(
          %{app_id: app.id, version: "2.0", image: "example/app:2.0", port: 3000},
          actor: user
        )

      assert version.default_env_vars == %{}
      assert version.configurable_env_vars == %{}
      assert Decimal.equal?(version.default_cpu_cores, Decimal.new("0.5"))
      assert version.default_memory_mb == 256
      assert version.default_storage_gb == 0
    end

    test "stores a configurable_env_vars schema", %{user: user, app: app} do
      schema = %{
        "SMTP_HOST" => %{
          "label" => "SMTP Host",
          "description" => "SMTP server hostname",
          "type" => "string",
          "required" => false,
          "default" => "",
          "secret" => false
        },
        "SMTP_PORT" => %{
          "label" => "Port",
          "description" => "",
          "type" => "integer",
          "required" => false,
          "default" => 587,
          "secret" => false
        }
      }

      version =
        AppVersion.create!(
          %{
            app_id: app.id,
            version: "3.0",
            image: "example/app:3.0",
            port: 3000,
            configurable_env_vars: schema
          },
          actor: user
        )

      # jsonb round-trip: keys and type values come back as strings.
      assert version.configurable_env_vars == schema
    end

    test "enforces unique version per app", %{user: user, app: app} do
      attrs = %{app_id: app.id, version: "1.0", image: "example/app:1.0", port: 8080}
      AppVersion.create!(attrs, actor: user)

      assert_raise Invalid, ~r/has already been taken/, fn ->
        AppVersion.create!(attrs, actor: user)
      end
    end

    test "allows the same version across different apps", %{user: user, app: app} do
      AppVersion.create!(
        %{app_id: app.id, version: "1.0", image: "example/app:1.0", port: 8080},
        actor: user
      )

      other_app = create_app!(user, "other-app")

      assert AppVersion.create!(
               %{app_id: other_app.id, version: "1.0", image: "example/other:1.0", port: 80},
               actor: user
             )
    end

    test "validates port range", %{user: user, app: app} do
      assert_raise Invalid, ~r/must be a valid port number/, fn ->
        AppVersion.create!(
          %{app_id: app.id, version: "1.0", image: "example/app:1.0", port: 70_000},
          actor: user
        )
      end
    end

    test "requires image", %{user: user, app: app} do
      assert_raise Invalid, ~r/is required/, fn ->
        AppVersion.create!(%{app_id: app.id, version: "1.0", port: 8080}, actor: user)
      end
    end
  end

  describe "read" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "version-read@example.com"})
      app = create_app!(user, "read-versioned-app")

      version =
        AppVersion.create!(
          %{app_id: app.id, version: "1.0", image: "example/app:1.0", port: 8080},
          actor: user
        )

      {:ok, version: version, app: app, user: user}
    end

    test "get_by_id returns the version", %{version: version, user: user} do
      found = AppVersion.get_by_id!(version.id, actor: user)
      assert found.id == version.id
    end

    test "loads its app", %{version: version, app: app, user: user} do
      loaded = Ash.load!(version, [:app], actor: user)
      assert loaded.app.id == app.id
    end
  end
end
