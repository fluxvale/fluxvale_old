defmodule FluxVale.Catalog.CategoryTest do
  use FluxVale.DataCase, async: true

  alias Ash.Error.Invalid
  alias FluxVale.Catalog.Category
  alias FluxVale.Identity.User

  describe "create" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "category-test@example.com"})
      {:ok, user: user}
    end

    test "creates a category with valid attributes", %{user: user} do
      category =
        Category.create!(
          %{name: "Databases", slug: "databases", description: "SQL and NoSQL stores."},
          actor: user
        )

      assert category.name == "Databases"
      assert category.slug == "databases"
      assert category.description == "SQL and NoSQL stores."
      assert category.id
      assert category.inserted_at
    end

    test "enforces unique slug", %{user: user} do
      Category.create!(%{name: "First", slug: "unique-slug"}, actor: user)

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Category.create!(%{name: "Second", slug: "unique-slug"}, actor: user)
      end
    end

    test "enforces unique name", %{user: user} do
      Category.create!(%{name: "Same Name", slug: "first"}, actor: user)

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Category.create!(%{name: "Same Name", slug: "second"}, actor: user)
      end
    end

    test "validates slug format", %{user: user} do
      assert_raise Invalid, ~r/must contain only lowercase/, fn ->
        Category.create!(%{name: "Bad", slug: "Has Spaces!"}, actor: user)
      end
    end

    test "requires authentication" do
      assert_raise Ash.Error.Forbidden, fn ->
        Category.create!(%{name: "No Auth", slug: "no-auth"})
      end
    end
  end

  describe "read" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "category-read@example.com"})
      category = Category.create!(%{name: "Read", slug: "read-test"}, actor: user)
      {:ok, category: category, user: user}
    end

    test "get_by_id returns the category", %{category: category, user: user} do
      found = Category.get_by_id!(category.id, actor: user)
      assert found.id == category.id
    end

    test "get_by_slug returns the category", %{category: category, user: user} do
      found = Category.get_by_slug!("read-test", actor: user)
      assert found.id == category.id
    end

    test "lists categories", %{category: category, user: user} do
      results = Category.read!(actor: user)
      ids = Enum.map(results, & &1.id)
      assert category.id in ids
    end
  end

  describe "destroy" do
    test "deletes a category" do
      user = Ash.Seed.seed!(User, %{email: "category-destroy@example.com"})
      category = Category.create!(%{name: "Destroy", slug: "destroy-test"}, actor: user)
      Category.destroy!(category, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Category.get_by_slug!("destroy-test", actor: user)
      end
    end
  end
end
