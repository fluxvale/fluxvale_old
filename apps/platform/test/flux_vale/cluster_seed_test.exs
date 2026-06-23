defmodule FluxVale.ClusterSeedTest do
  @moduledoc """
  Tests for the cluster seed flow (`FluxVale.Seeds.seed_clusters!/0`).

  Covers correctness (the EU cluster appears with the right shape) and
  idempotency (running the seed twice produces no duplicates).
  """

  use FluxVale.DataCase, async: true

  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Seeds

  describe "seed_clusters!/0" do
    test "creates the EU cluster with in-cluster config" do
      assert :ok == Seeds.seed_clusters!()

      cluster = Cluster.get_by_slug!("eu-default", authorize?: false)

      assert cluster.name == "EU (Default)"
      assert cluster.region == "eu"
      assert cluster.environment == :production
      assert cluster.status == :active
      assert is_nil(cluster.kubeconfig_path)
    end

    test "is idempotent — running twice does not create duplicates" do
      assert :ok == Seeds.seed_clusters!()
      assert :ok == Seeds.seed_clusters!()

      cluster = Cluster.get_by_slug!("eu-default", authorize?: false)
      assert cluster.name == "EU (Default)"
    end

    test "creates the cluster when it does not exist" do
      # Destroy the pre-seeded cluster to exercise the creation path.
      existing = Cluster.get_by_slug!("eu-default", authorize?: false)
      Ash.destroy!(existing, authorize?: false)

      assert :ok == Seeds.seed_clusters!()

      cluster = Cluster.get_by_slug!("eu-default", authorize?: false)
      assert cluster.name == "EU (Default)"
      assert cluster.region == "eu"
    end
  end
end
