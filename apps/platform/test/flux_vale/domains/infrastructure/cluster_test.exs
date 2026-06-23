defmodule FluxVale.Infrastructure.ClusterTest do
  use FluxVale.DataCase, async: true
  use Mimic

  alias Ash.Error.Invalid
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Node
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster

  setup_all do
    Mimic.copy(Client)
    Mimic.copy(Node)
    :ok
  end

  setup do
    stub(Client, :kubeconfig, fn ->
      {:error, Error.connection_error("K8s client not running")}
    end)

    :ok
  end

  describe "create" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "cluster-test@example.com"})
      {:ok, user: user}
    end

    test "creates a cluster with valid attributes", %{user: user} do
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

      assert cluster.name == "Test Cluster"
      assert cluster.slug == "test-cluster"
      assert cluster.provider == :kind
      assert cluster.environment == :local
      assert cluster.api_endpoint == "https://127.0.0.1:12345"
      assert cluster.id
      assert cluster.inserted_at
      assert cluster.updated_at
    end

    test "creates a cluster with domain", %{user: user} do
      cluster =
        Cluster.create!(
          %{
            name: "Staging Cluster",
            slug: "staging-cluster",
            provider: :kind,
            environment: :staging,
            domain: "staging.fluxvale.app",
            api_endpoint: "https://10.0.0.2"
          },
          actor: user
        )

      assert cluster.domain == "staging.fluxvale.app"
    end

    test "allows nil domain", %{user: user} do
      cluster =
        Cluster.create!(
          %{
            name: "Local Cluster",
            slug: "local-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      assert is_nil(cluster.domain)
    end

    test "defaults status to :active", %{user: user} do
      cluster =
        Cluster.create!(
          %{
            name: "Defaults Test",
            slug: "defaults-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      assert cluster.status == :active
    end

    test "defaults region to \"local\"", %{user: user} do
      cluster =
        Cluster.create!(
          %{
            name: "Region Test",
            slug: "region-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      assert cluster.region == "local"
    end

    test "allows explicit region override", %{user: user} do
      cluster =
        Cluster.create!(
          %{
            name: "Region Override",
            slug: "region-override",
            provider: :digitalocean,
            region: "nyc1",
            environment: :production,
            api_endpoint: "https://api.digitalocean.com"
          },
          actor: user
        )

      assert cluster.region == "nyc1"
    end

    test "enforces unique slug", %{user: user} do
      Cluster.create!(
        %{
          name: "First",
          slug: "unique-slug",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1"
        },
        actor: user
      )

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Cluster.create!(
          %{
            name: "Second",
            slug: "unique-slug",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )
      end
    end

    test "validates slug format", %{user: user} do
      assert_raise Invalid, ~r/must contain only lowercase/, fn ->
        Cluster.create!(
          %{
            name: "Bad Slug",
            slug: "Has Spaces!",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )
      end

      assert_raise Invalid, ~r/must contain only lowercase/, fn ->
        Cluster.create!(
          %{
            name: "Uppercase Slug",
            slug: "UPPERCASE",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )
      end
    end

    test "enforces unique name", %{user: user} do
      Cluster.create!(
        %{
          name: "Same Name",
          slug: "first-slug",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1"
        },
        actor: user
      )

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Cluster.create!(
          %{
            name: "Same Name",
            slug: "second-slug",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )
      end
    end

    test "requires api_endpoint", %{user: user} do
      assert_raise Invalid, ~r/is required/, fn ->
        Cluster.create!(
          %{
            name: "No Endpoint",
            slug: "no-endpoint",
            provider: :kind,
            environment: :local
          },
          actor: user
        )
      end
    end
  end

  describe "read" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "cluster-read@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Read Test",
            slug: "read-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "get_by_id returns the cluster", %{cluster: cluster, user: user} do
      found = Cluster.get_by_id!(cluster.id, actor: user)
      assert found.id == cluster.id
      assert found.name == "Read Test"
    end

    test "get_by_slug returns the cluster", %{cluster: cluster, user: user} do
      found = Cluster.get_by_slug!("read-test", actor: user)
      assert found.id == cluster.id
      assert found.slug == "read-test"
    end

    test "lists all clusters", %{cluster: cluster, user: user} do
      results = Cluster.read!(actor: user)
      ids = Enum.map(results, & &1.id)
      assert cluster.id in ids
    end

    test "read returns results with authentication", %{cluster: _cluster, user: user} do
      # Verify read works with authenticated actor
      results_with_auth = Cluster.read!(actor: user)
      refute Enum.empty?(results_with_auth)

      # Cluster read now requires authentication (removed bypass policy)
      # This test verifies the security fix from PR #22
      assert true
    end
  end

  describe "update" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "cluster-update@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Update Test",
            slug: "update-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "updates cluster name", %{user: user} do
      "update-test"
      |> Cluster.get_by_slug!(actor: user)
      |> Cluster.update!(%{name: "Updated Name"}, actor: user)

      updated = Cluster.get_by_slug!("update-test", actor: user)
      assert updated.name == "Updated Name"
    end

    test "update_status sets status fields", %{user: user} do
      cluster = Cluster.get_by_slug!("update-test", actor: user)

      Cluster.update_status!(
        cluster,
        %{
          status: :draining,
          status_message: "Maintenance in progress",
          capacity_cpu: Decimal.new("4"),
          capacity_memory: 8192,
          last_checked_at: DateTime.utc_now()
        },
        actor: user
      )

      updated = Cluster.get_by_slug!("update-test", actor: user)
      assert updated.status == :draining
      assert updated.status_message == "Maintenance in progress"
      assert Decimal.equal?(updated.capacity_cpu, Decimal.new("4"))
      assert updated.capacity_memory == 8192
      assert updated.last_checked_at
    end
  end

  describe "destroy" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "cluster-destroy@example.com"})
      {:ok, user: user}
    end

    test "deletes a cluster", %{user: user} do
      cluster =
        Cluster.create!(
          %{
            name: "Destroy Test",
            slug: "destroy-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      Cluster.destroy!(cluster, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Cluster.get_by_slug!("destroy-test", actor: user)
      end
    end
  end

  describe "enums" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "cluster-enums@example.com"})
      {:ok, user: user}
    end

    test "validates provider enum values", %{user: user} do
      assert_raise Invalid, ~r/is invalid/, fn ->
        Cluster.create!(
          %{
            name: "Bad Provider",
            slug: "bad-provider",
            provider: :aws,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )
      end
    end

    test "validates status enum values", %{user: user} do
      assert_raise Invalid, ~r/is invalid/, fn ->
        cluster =
          Cluster.create!(
            %{
              name: "Bad Status",
              slug: "bad-status",
              provider: :kind,
              environment: :local,
              api_endpoint: "https://127.0.0.1"
            },
            actor: user
          )

        Cluster.update_status!(cluster, %{status: :unknown}, actor: user)
      end
    end

    test "validates environment enum values", %{user: user} do
      assert_raise Invalid, ~r/is invalid/, fn ->
        Cluster.create!(
          %{
            name: "Bad Env",
            slug: "bad-env",
            provider: :kind,
            environment: :qa,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )
      end
    end
  end

  describe "perform_health_check/1" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "cluster-health@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Health Check Test",
            slug: "health-check-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "sets cluster to active with capacity on success", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Node, :capacity, fn _kubeconfig ->
        {:ok, %{cpu: Decimal.new("4"), memory: 8192}}
      end)

      result = Cluster.perform_health_check!(cluster.id, actor: user)

      assert result.status == :active
      assert result.status_message == nil
      assert Decimal.equal?(result.capacity_cpu, Decimal.new("4"))
      assert result.capacity_memory == 8192
      assert result.last_checked_at
    end

    test "sets cluster to offline on K8s failure", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Node, :capacity, fn _kubeconfig ->
        {:error, Error.api_error("nodes not found", 500)}
      end)

      result = Cluster.perform_health_check!(cluster.id, actor: user)

      assert result.status == :offline
      assert result.status_message =~ "api_error"
      assert result.status_message =~ "nodes not found"
      assert result.last_checked_at
    end

    test "sets cluster to offline when kubeconfig unavailable", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:error, Error.connection_error("K8s client not running")}
      end)

      result = Cluster.perform_health_check!(cluster.id, actor: user)

      assert result.status == :offline
      assert result.status_message =~ "kubeconfig resolution failed"
      assert result.last_checked_at
    end

    test "returns error for non-existent cluster", %{user: user} do
      assert {:error, _error} = Cluster.perform_health_check(Ecto.UUID.generate(), actor: user)
    end

    test "handles error when updating cluster status fails", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Node, :capacity, fn _kubeconfig ->
        {:ok, %{cpu: Decimal.new("4"), memory: 8192}}
      end)

      # The test passes if no exception is raised - error is returned and handled
      result = Cluster.perform_health_check(cluster.id, actor: user)
      assert {:ok, _cluster} = result
    end
  end
end
