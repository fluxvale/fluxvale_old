defmodule FluxVale.Catalog.AppTest do
  use FluxVale.DataCase, async: true

  alias Ash.Error.Invalid
  alias FluxVale.Catalog.App
  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Catalog.Category
  alias FluxVale.Identity.User

  defp create_category!(user, slug) do
    Category.create!(%{name: "Cat #{slug}", slug: slug}, actor: user)
  end

  describe "create" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "app-test@example.com"})
      category = create_category!(user, "app-test-cat")
      {:ok, user: user, category: category}
    end

    test "creates an app with valid attributes", %{user: user, category: category} do
      app =
        App.create!(
          %{
            name: "Nginx",
            slug: "nginx",
            tagline: "Web server",
            description: "High-performance web server and reverse proxy.",
            source_url: "https://nginx.org",
            docs_url: "https://nginx.org/en/docs",
            category_id: category.id
          },
          actor: user
        )

      assert app.name == "Nginx"
      assert app.slug == "nginx"
      assert app.tagline == "Web server"
      assert app.category_id == category.id
    end

    test "enforces unique slug", %{user: user, category: category} do
      attrs = %{name: "A", slug: "dup-slug", category_id: category.id}
      App.create!(attrs, actor: user)

      assert_raise Invalid, ~r/has already been taken/, fn ->
        App.create!(%{attrs | name: "B"}, actor: user)
      end
    end

    test "validates slug format", %{user: user, category: category} do
      assert_raise Invalid, ~r/must contain only lowercase/, fn ->
        App.create!(%{name: "Bad", slug: "UPPER", category_id: category.id}, actor: user)
      end
    end

    test "requires category", %{user: user} do
      assert_raise Invalid, ~r/is required/, fn ->
        App.create!(%{name: "No Cat", slug: "no-cat"}, actor: user)
      end
    end
  end

  describe "relationships" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "app-rel@example.com"})
      category = create_category!(user, "app-rel-cat")
      {:ok, user: user, category: category}
    end

    test "app loads its category and app_versions", %{user: user, category: category} do
      app =
        App.create!(%{name: "With Rel", slug: "with-rel", category_id: category.id}, actor: user)

      AppVersion.create!(
        %{
          app_id: app.id,
          version: "1.0",
          image: "example/app:1.0",
          port: 8080
        },
        actor: user
      )

      loaded = Ash.load!(app, [:category, :app_versions], actor: user)
      assert loaded.category.id == category.id
      assert length(loaded.app_versions) == 1
      assert hd(loaded.app_versions).version == "1.0"
    end
  end

  describe "read" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "app-read@example.com"})
      category = create_category!(user, "app-read-cat")
      app = App.create!(%{name: "Read", slug: "read-app", category_id: category.id}, actor: user)
      {:ok, app: app, user: user}
    end

    test "get_by_slug returns the app", %{app: app, user: user} do
      found = App.get_by_slug!("read-app", actor: user)
      assert found.id == app.id
    end

    test "lists apps", %{app: app, user: user} do
      results = App.read!(actor: user)
      ids = Enum.map(results, & &1.id)
      assert app.id in ids
    end
  end
end
