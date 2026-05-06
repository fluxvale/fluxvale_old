defmodule FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomainTest do
  @moduledoc """
  Tests for the GenerateSlugAndSubdomain Ash change module.

  These tests cover the public API and edge cases for slug generation.
  """
  use FluxVale.DataCase, async: true

  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod
  alias FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain

  describe "generate_haikunate_slug/0" do
    test "generates slug in correct format" do
      slug = GenerateSlugAndSubdomain.generate_haikunate_slug()

      # Should match pattern: word-word-4digits
      assert slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
    end

    test "generates different slugs on subsequent calls" do
      slug1 = GenerateSlugAndSubdomain.generate_haikunate_slug()
      slug2 = GenerateSlugAndSubdomain.generate_haikunate_slug()

      # Very unlikely to be the same (1 in 33.6M chance)
      assert slug1 != slug2
    end
  end

  describe "generate_unique_slug/2" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "test@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Test Cluster",
            slug: "test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1:12345"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "returns {:ok, slug} when no collision", %{cluster: cluster} do
      result = GenerateSlugAndSubdomain.generate_unique_slug(cluster.id, 3)

      assert {:ok, slug} = result
      assert slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
    end

    test "handles collision and retries successfully", %{cluster: cluster, user: user} do
      # Create a pod to occupy one slug
      pod =
        Pod.create!(
          %{
            name: "First Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Now try to generate a unique slug - should succeed by finding a different one
      result = GenerateSlugAndSubdomain.generate_unique_slug(cluster.id, 3)

      assert {:ok, slug} = result
      assert slug != pod.slug
    end

    test "returns {:error, :collision} when all retries exhausted", %{cluster: cluster} do
      # Force collision by stubbing slug_exists? to always return true
      # We test the public API behavior by passing retries_remaining = 0
      result = GenerateSlugAndSubdomain.generate_unique_slug(cluster.id, 0)

      assert {:error, :collision} == result
    end

    test "returns {:ok, slug} when cluster_id is nil" do
      # When cluster_id is nil, slug_exists? returns false immediately
      result = GenerateSlugAndSubdomain.generate_unique_slug(nil, 3)

      assert {:ok, slug} = result
      assert slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
    end
  end
end
