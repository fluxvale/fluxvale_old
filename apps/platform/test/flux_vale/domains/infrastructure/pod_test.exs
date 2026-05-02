defmodule FluxVale.Infrastructure.PodTest do
  use FluxVale.DataCase, async: true
  use Mimic

  alias Ash.Error.Invalid
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Deployment
  alias FluxVale.Clients.K8s.Resources.Ingress
  alias FluxVale.Clients.K8s.Resources.Namespace
  alias FluxVale.Clients.K8s.Resources.PersistentVolumeClaim
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.K8s.Resources.Service
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod

  setup_all do
    Mimic.copy(Client)
    Mimic.copy(Namespace)
    Mimic.copy(Deployment)
    Mimic.copy(Service)
    Mimic.copy(Ingress)
    Mimic.copy(PersistentVolumeClaim)
    Mimic.copy(Secret)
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

    test "creates a pod with valid attributes", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "My App",
            slug: "my-app",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "my-app"
          },
          actor: user
        )

      assert pod.name == "My App"
      assert pod.slug == "my-app"
      assert pod.cluster_id == cluster.id
      assert pod.user_id == user.id
      assert pod.image == "nginx:alpine"
      assert pod.port == 80
      assert pod.subdomain == "my-app"
      assert pod.status == :pending
      assert pod.id
      assert pod.inserted_at
      assert pod.updated_at
    end

    test "defaults status to :pending", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Defaults Test",
            slug: "defaults-test",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "defaults-test"
          },
          actor: user
        )

      assert pod.status == :pending
    end

    test "defaults cpu to 0.5 cores", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "CPU Test",
            slug: "cpu-test",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "cpu-test"
          },
          actor: user
        )

      assert Decimal.equal?(pod.cpu_cores, Decimal.new("0.5"))
    end

    test "defaults memory to 256 MB", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Memory Test",
            slug: "memory-test",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "memory-test"
          },
          actor: user
        )

      assert pod.memory_mb == 256
    end

    test "defaults storage to 0 GB", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Storage Test",
            slug: "storage-test",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "storage-test"
          },
          actor: user
        )

      assert pod.storage_gb == 0
    end

    test "defaults env_vars to empty map", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Env Test",
            slug: "env-test",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "env-test"
          },
          actor: user
        )

      assert pod.env_vars == %{}
    end

    test "enforces unique slug per cluster", %{cluster: cluster, user: user} do
      Pod.create!(
        %{
          name: "First",
          slug: "unique-slug",
          cluster_id: cluster.id,
          user_id: user.id,
          image: "nginx:alpine",
          port: 80,
          subdomain: "unique-slug"
        },
        actor: user
      )

      assert_raise Invalid, ~r/has already been taken/, fn ->
        Pod.create!(
          %{
            name: "Second",
            slug: "unique-slug",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "unique-slug-2"
          },
          actor: user
        )
      end
    end

    test "allows same slug on different clusters", %{cluster: cluster, user: user} do
      cluster2 =
        Cluster.create!(
          %{
            name: "Test Cluster 2",
            slug: "test-cluster-2",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1:12346"
          },
          actor: user
        )

      Pod.create!(
        %{
          name: "First",
          slug: "same-slug",
          cluster_id: cluster.id,
          user_id: user.id,
          image: "nginx:alpine",
          port: 80,
          subdomain: "same-slug"
        },
        actor: user
      )

      pod2 =
        Pod.create!(
          %{
            name: "Second",
            slug: "same-slug",
            cluster_id: cluster2.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "same-slug-2"
          },
          actor: user
        )

      assert pod2.slug == "same-slug"
      assert pod2.cluster_id == cluster2.id
    end

    test "validates slug format", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/must contain only lowercase/, fn ->
        Pod.create!(
          %{
            name: "Bad Slug",
            slug: "Has Spaces!",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "bad-slug"
          },
          actor: user
        )
      end

      assert_raise Invalid, ~r/must contain only lowercase/, fn ->
        Pod.create!(
          %{
            name: "Uppercase Slug",
            slug: "UPPERCASE",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "uppercase-slug"
          },
          actor: user
        )
      end
    end

    test "validates env_vars values must be strings", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/all env var keys and values must be strings/, fn ->
        Pod.create!(
          %{
            name: "Bad Env Value",
            slug: "bad-env-value",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "bad-env-value",
            env_vars: %{"KEY" => 123}
          },
          actor: user
        )
      end
    end

    test "validates env_vars keys must be strings", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/all env var keys and values must be strings/, fn ->
        Pod.create!(
          %{
            name: "Bad Env Key",
            slug: "bad-env-key",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "bad-env-key",
            env_vars: %{123 => "value"}
          },
          actor: user
        )
      end
    end

    test "allows empty env_vars map", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Empty Env",
            slug: "empty-env",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "empty-env",
            env_vars: %{}
          },
          actor: user
        )

      assert pod.env_vars == %{}
    end

    test "allows string env_vars", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Good Env",
            slug: "good-env",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "good-env",
            env_vars: %{"DATABASE_URL" => "postgres://localhost/db", "PORT" => "3000"}
          },
          actor: user
        )

      assert pod.env_vars["DATABASE_URL"] == "postgres://localhost/db"
      assert pod.env_vars["PORT"] == "3000"
    end

    test "validates port must be between 1 and 65535", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/must be a valid port number/, fn ->
        Pod.create!(
          %{
            name: "Bad Port",
            slug: "bad-port",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 0,
            subdomain: "bad-port"
          },
          actor: user
        )
      end

      assert_raise Invalid, ~r/must be a valid port number/, fn ->
        Pod.create!(
          %{
            name: "Bad Port 2",
            slug: "bad-port-2",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 65_536,
            subdomain: "bad-port-2"
          },
          actor: user
        )
      end

      assert_raise Invalid, ~r/must be a valid port number/, fn ->
        Pod.create!(
          %{
            name: "Bad Port 3",
            slug: "bad-port-3",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: -1,
            subdomain: "bad-port-3"
          },
          actor: user
        )
      end
    end

    test "requires image", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/is required/, fn ->
        Pod.create!(
          %{
            name: "No Image",
            slug: "no-image",
            cluster_id: cluster.id,
            user_id: user.id,
            port: 80,
            subdomain: "no-image"
          },
          actor: user
        )
      end
    end

    test "requires port", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/is required/, fn ->
        Pod.create!(
          %{
            name: "No Port",
            slug: "no-port",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            subdomain: "no-port"
          },
          actor: user
        )
      end
    end

    test "requires subdomain", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/is required/, fn ->
        Pod.create!(
          %{
            name: "No Subdomain",
            slug: "no-subdomain",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )
      end
    end
  end

  describe "read" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "read@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Read Test Cluster",
            slug: "read-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      pod =
        Pod.create!(
          %{
            name: "Read Test Pod",
            slug: "read-test-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "read-test-pod"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user, pod: pod}
    end

    test "get_by_id returns the pod", %{pod: pod, user: user} do
      found = Pod.get_by_id!(pod.id, actor: user)
      assert found.id == pod.id
      assert found.name == "Read Test Pod"
    end

    test "get_by_slug_and_cluster returns the pod", %{cluster: cluster, pod: pod, user: user} do
      found = Pod.get_by_slug_and_cluster!("read-test-pod", cluster.id, actor: user)
      assert found.id == pod.id
      assert found.slug == "read-test-pod"
    end

    test "lists all pods", %{pod: pod, user: user} do
      results = Pod.read!(actor: user)
      ids = Enum.map(results, & &1.id)
      assert pod.id in ids
    end
  end

  describe "update" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "update@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Update Test Cluster",
            slug: "update-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      pod =
        Pod.create!(
          %{
            name: "Update Test Pod",
            slug: "update-test-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "update-test-pod"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user, pod: pod}
    end

    test "updates pod name", %{cluster: cluster, pod: pod, user: user} do
      Pod.update!(pod, %{name: "Updated Name"}, actor: user)

      updated = Pod.get_by_slug_and_cluster!("update-test-pod", cluster.id, actor: user)
      assert updated.name == "Updated Name"
    end

    test "updates env_vars", %{cluster: cluster, pod: pod, user: user} do
      Pod.update!(pod, %{env_vars: %{"NEW_VAR" => "new_value"}}, actor: user)

      updated = Pod.get_by_slug_and_cluster!("update-test-pod", cluster.id, actor: user)
      assert updated.env_vars["NEW_VAR"] == "new_value"
    end

    test "update_status sets status fields", %{cluster: _cluster, pod: pod, user: user} do
      # First transition to deploying (valid from pending)
      {:ok, deploying_pod} =
        Pod.update_status(
          pod,
          %{
            status: :deploying,
            namespace: "app-test123",
            status_message: "Deploying..."
          },
          actor: user
        )

      assert deploying_pod.status == :deploying
      assert deploying_pod.namespace == "app-test123"

      # Then transition to running (valid from deploying)
      {:ok, running_pod} =
        Pod.update_status(
          deploying_pod,
          %{
            status: :running,
            status_message: "Pod is running"
          },
          actor: user
        )

      assert running_pod.status == :running
      assert running_pod.status_message == "Pod is running"
    end
  end

  describe "destroy" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "destroy@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Destroy Test Cluster",
            slug: "destroy-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "deletes a pending pod without K8s cleanup", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Destroy Test Pod",
            slug: "destroy-test-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "destroy-test-pod"
          },
          actor: user
        )

      assert pod.status == :pending

      Pod.destroy!(pod, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Pod.get_by_slug_and_cluster!("destroy-test-pod", cluster.id, actor: user)
      end
    end
  end

  describe "deploy/1" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "deploy@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Deploy Test Cluster",
            slug: "deploy-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "successful deploy creates all K8s resources and sets status to running", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kubeconfig, name, _spec ->
        assert String.starts_with?(name, "app-")
        {:ok, %{"metadata" => %{"name" => name}}}
      end)

      reject(PersistentVolumeClaim, :create, 4)
      reject(Secret, :create, 4)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.image == "nginx:alpine"
        assert spec.port == 80
        assert spec.cpu == 0.5
        assert spec.memory == 256
        {:ok, %{}}
      end)

      expect(Service, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.port == 80
        assert spec.target_port == 80
        {:ok, %{}}
      end)

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.subdomain == "deploy-test-pod"
        assert spec.tls == false
        assert spec.domain == "localhost"
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Deploy Test Pod",
            slug: "deploy-test-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "deploy-test-pod"
          },
          actor: user
        )

      assert pod.status == :pending

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :running
      assert String.starts_with?(result.namespace, "app-")
    end

    test "deploy with storage creates PVC", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kubeconfig, _name, _spec ->
        {:ok, %{}}
      end)

      expect(PersistentVolumeClaim, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.size == "5Gi"
        {:ok, %{}}
      end)

      reject(Secret, :create, 4)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.pvc_name == "app-data"
        assert spec.storage_mount == "/data"
        {:ok, %{}}
      end)

      expect(Service, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Storage Pod",
            slug: "storage-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "storage-pod",
            storage_gb: 5
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :running
    end

    test "deploy with env_vars creates Secret", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kubeconfig, _name, _spec ->
        {:ok, %{}}
      end)

      reject(PersistentVolumeClaim, :create, 4)

      expect(Secret, :create, fn _kubeconfig, _namespace, _name, data ->
        assert data["DATABASE_URL"] == "postgres://localhost/db"
        {:ok, %{}}
      end)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Service, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Env Pod",
            slug: "env-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "env-pod",
            env_vars: %{"DATABASE_URL" => "postgres://localhost/db"}
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :running
    end

    test "deploy fails on K8s error and sets status to :error", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kc, _name, _spec ->
        {:ok, %{}}
      end)

      reject(PersistentVolumeClaim, :create, 4)
      reject(Secret, :create, 4)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:error, Error.api_error("deployment failed", 500)}
      end)

      pod =
        Pod.create!(
          %{
            name: "Fail Pod",
            slug: "fail-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "fail-pod"
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :error
      assert result.status_message =~ "Deploy failed"
      assert String.starts_with?(result.namespace, "app-")
    end

    test "deploy returns error when pod is already running", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Running Pod",
            slug: "running-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "running-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-running"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      assert {:error, _error} = Pod.deploy(running_pod, actor: user)
    end
  end

  describe "stop/1 and start/1" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "stopstart@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Stop Start Test Cluster",
            slug: "stop-start-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "stop scales deployment to 0 and sets status to :stopped", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Deployment, :scale, fn _kubeconfig, _namespace, _name, replicas ->
        assert replicas == 0
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Stop Pod",
            slug: "stop-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "stop-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      result = Pod.stop!(running_pod, actor: user)
      assert result.status == :stopped
    end

    test "start scales deployment to 1 and sets status to :running", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Deployment, :scale, fn _kubeconfig, _namespace, _name, replicas ->
        assert replicas == 1
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Start Pod",
            slug: "start-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "start-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running -> stopped
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)
      {:ok, stopped_pod} = Pod.update_status(running_pod, %{status: :stopped}, actor: user)

      result = Pod.start!(stopped_pod, actor: user)
      assert result.status == :running
    end

    test "stop returns error when pod is not running", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Pending Pod",
            slug: "pending-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "pending-pod"
          },
          actor: user
        )

      assert {:error, _error} = Pod.stop(pod, actor: user)
    end

    test "start returns error when pod is not stopped", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Pending Pod 2",
            slug: "pending-pod-2",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "pending-pod-2"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test456"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      assert {:error, _error} = Pod.start(running_pod, actor: user)
    end
  end

  describe "destroy_k8s/1" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "destroyk8s@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Destroy K8s Test Cluster",
            slug: "destroy-k8s-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "tears down all K8s resources in reverse order", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app-ingress"
        :ok
      end)

      expect(Service, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app"
        :ok
      end)

      expect(Deployment, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app"
        :ok
      end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app-env"
        {:error, %Error{reason: :not_found, message: "secret not found"}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app-data"
        {:error, %Error{reason: :not_found, message: "pvc not found"}}
      end)

      expect(Namespace, :delete, fn _kubeconfig, _name ->
        :ok
      end)

      pod =
        Pod.create!(
          %{
            name: "Destroy K8s Pod",
            slug: "destroy-k8s-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "destroy-k8s-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      result = Pod.destroy_k8s!(running_pod, actor: user)
      assert result.id == pod.id
    end

    test "returns error when pod is in pending state without namespace", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Pending Destroy Pod",
            slug: "pending-destroy-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "pending-destroy-pod"
          },
          actor: user
        )

      assert pod.status == :pending
      assert pod.namespace == nil

      # destroy_k8s requires a namespace (pod must be in running/stopped/error/deploying state)
      assert {:error, _changeset} = Pod.destroy_k8s(pod, actor: user)
    end

    test "returns error when kubeconfig is unavailable", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:error, Error.connection_error("K8s client not running")}
      end)

      pod =
        Pod.create!(
          %{
            name: "Kubeconfig Fail Pod",
            slug: "kubeconfig-fail-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "kubeconfig-fail-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      # Returns {:ok, pod} with error status (consistent with deploy behavior)
      assert {:ok, error_pod} = Pod.destroy_k8s(running_pod, actor: user)
      assert error_pod.status == :error
      assert error_pod.status_message =~ "K8s client not running"
    end
  end

  describe "destroy with K8s cleanup" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "destroy-running@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Destroy Running Cluster",
            slug: "destroy-running-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "destroys running pod with K8s cleanup before DB deletion", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app-ingress"
        :ok
      end)

      expect(Service, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app"
        :ok
      end)

      expect(Deployment, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app"
        :ok
      end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app-env"
        {:error, %Error{reason: :not_found, message: "secret not found"}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, name ->
        assert name == "app-data"
        {:error, %Error{reason: :not_found, message: "pvc not found"}}
      end)

      expect(Namespace, :delete, fn _kc, _name ->
        :ok
      end)

      pod =
        Pod.create!(
          %{
            name: "Destroy Running Pod",
            slug: "destroy-running-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "destroy-running-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      Pod.destroy!(running_pod, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Pod.get_by_slug_and_cluster!("destroy-running-pod", cluster.id, actor: user)
      end
    end

    test "blocks DB deletion when K8s teardown fails", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :api_error, message: "ingress delete failed"}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Destroy Fail Pod",
            slug: "destroy-fail-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "destroy-fail-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      assert {:error, _error} = Pod.destroy(running_pod, actor: user)

      pod_still_exists = Pod.get_by_slug_and_cluster!("destroy-fail-pod", cluster.id, actor: user)
      assert pod_still_exists.status == :running
    end

    test "allows DB deletion when namespace does not exist", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Service, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(Namespace, :delete, fn _kc, _ns -> {:error, %Error{reason: :not_found}} end)

      pod =
        Pod.create!(
          %{
            name: "Missing Namespace Pod",
            slug: "missing-namespace-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "missing-namespace-pod"
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-nonexistent"}, actor: user)

      {:ok, running_pod} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      Pod.destroy!(running_pod, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Pod.get_by_slug_and_cluster!("missing-namespace-pod", cluster.id, actor: user)
      end
    end
  end

  describe "deploy error handling" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "deploy-error@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Deploy Error Cluster",
            slug: "deploy-error-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "returns error for non-existent pod ID" do
      user = Ash.Seed.seed!(User, %{email: "no-pod@example.com"})
      non_existent_id = Ecto.UUID.generate()
      assert {:error, _error} = Pod.get_by_id(non_existent_id, actor: user)
    end

    test "retry deploy from error state succeeds", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kc, _name, _spec ->
        {:ok, %{}}
      end)

      reject(PersistentVolumeClaim, :create, 4)
      reject(Secret, :create, 4)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Service, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Retry Pod",
            slug: "retry-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "retry-pod"
          },
          actor: user
        )

      Pod.update_status!(pod, %{status: :error, namespace: "app-test123"}, actor: user)

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :running
    end

    test "returns error when kubeconfig is unavailable", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:error, Error.connection_error("K8s client not running")}
      end)

      pod =
        Pod.create!(
          %{
            name: "Kubeconfig Error Pod",
            slug: "kubeconfig-error-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "kubeconfig-error-pod"
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :error
      assert result.status_message =~ "Deploy failed"
    end
  end

  describe "relationships" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "relationship@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Relationship Test Cluster",
            slug: "relationship-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "belongs_to cluster relationship works", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Relationship Pod",
            slug: "relationship-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "relationship-pod"
          },
          actor: user
        )

      assert pod.cluster_id == cluster.id
    end

    test "belongs_to user relationship works", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Relationship Pod 2",
            slug: "relationship-pod-2",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "relationship-pod-2"
          },
          actor: user
        )

      assert pod.user_id == user.id
    end

    test "Ash.load traverses cluster relationship", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Load Cluster Pod",
            slug: "load-cluster-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "load-cluster-pod"
          },
          actor: user
        )

      # Load the cluster relationship
      loaded_pod = Ash.load!(pod, :cluster, actor: user)

      # Verify we can access the actual cluster record
      assert loaded_pod.cluster.id == cluster.id
      assert loaded_pod.cluster.name == "Relationship Test Cluster"
    end

    test "Ash.load traverses user relationship", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Load User Pod",
            slug: "load-user-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "load-user-pod"
          },
          actor: user
        )

      # Load the user relationship
      loaded_pod = Ash.load!(pod, :user, actor: user)

      # Verify we can access the actual user record
      assert loaded_pod.user.id == user.id
      # Email is a CiString, compare as strings
      assert to_string(loaded_pod.user.email) == "relationship@example.com"
    end

    test "Ash.load can load both relationships at once", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Load Both Pod",
            slug: "load-both-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "load-both-pod"
          },
          actor: user
        )

      # Load both relationships
      loaded_pod = Ash.load!(pod, [:cluster, :user], actor: user)

      # Verify both relationships are loaded
      assert loaded_pod.cluster.id == cluster.id
      assert loaded_pod.user.id == user.id
      assert loaded_pod.cluster.__struct__ == Cluster
      assert loaded_pod.user.__struct__ == User
    end

    test "creating pod with non-existent cluster_id fails with FK constraint", %{user: user} do
      non_existent_cluster_id = "11111111-1111-1111-1111-111111111111"

      assert {:error, changeset} =
               Pod.create(
                 %{
                   name: "Bad Cluster Pod",
                   slug: "bad-cluster-pod",
                   cluster_id: non_existent_cluster_id,
                   user_id: user.id,
                   image: "nginx:alpine",
                   port: 80,
                   subdomain: "bad-cluster-pod"
                 },
                 authorize?: false
               )

      assert Enum.any?(changeset.errors, fn error -> error.field == :cluster_id end)
    end

    test "creating pod with non-existent user_id fails with FK constraint", %{cluster: cluster} do
      non_existent_user_id = "22222222-2222-2222-2222-222222222222"

      assert {:error, changeset} =
               Pod.create(
                 %{
                   name: "Bad User Pod",
                   slug: "bad-user-pod",
                   cluster_id: cluster.id,
                   user_id: non_existent_user_id,
                   image: "nginx:alpine",
                   port: 80,
                   subdomain: "bad-user-pod"
                 },
                 authorize?: false
               )

      assert Enum.any?(changeset.errors, fn error -> error.field == :user_id end)
    end
  end

  describe "state transition validations" do
    setup do
      user = Ash.Seed.seed!(User, %{email: "state-test@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "State Test Cluster",
            slug: "state-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "update_status allows valid pending -> deploying transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Pending Pod",
            slug: "pending-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "pending-pod"
          },
          actor: user
        )

      assert pod.status == :pending

      # Valid transition: pending -> deploying
      assert {:ok, updated} =
               Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      assert updated.status == :deploying
    end

    test "update_status allows valid deploying -> running transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Deploying Pod",
            slug: "deploying-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "deploying-pod"
          },
          actor: user
        )

      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      # Valid transition: deploying -> running
      assert {:ok, updated} = Pod.update_status(deploying_pod, %{status: :running}, actor: user)
      assert updated.status == :running
    end

    test "update_status rejects invalid pending -> running transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Pending Pod",
            slug: "pending-invalid-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "pending-invalid-pod"
          },
          actor: user
        )

      # Invalid transition: pending -> running (must go through deploying)
      assert {:error, changeset} = Pod.update_status(pod, %{status: :running}, actor: user)
      assert Enum.any?(changeset.errors, fn error -> error.field == :status end)
    end

    test "update_status rejects invalid running -> deploying transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Running Pod",
            slug: "running-invalid-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "running-invalid-pod"
          },
          actor: user
        )

      {:ok, deploying} =
        Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      {:ok, running} = Pod.update_status(deploying, %{status: :running}, actor: user)

      # Invalid transition: running -> deploying (must go through stopped or error)
      assert {:error, changeset} = Pod.update_status(running, %{status: :deploying}, actor: user)
      assert Enum.any?(changeset.errors, fn error -> error.field == :status end)
    end

    test "update_status allows error from any state", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Error Test Pod",
            slug: "error-test-pod",
            cluster_id: cluster.id,
            user_id: user.id,
            image: "nginx:alpine",
            port: 80,
            subdomain: "error-test-pod"
          },
          actor: user
        )

      # Can transition to error from pending
      assert {:ok, error_pod} =
               Pod.update_status(pod, %{status: :error, status_message: "test error"}, actor: user)

      assert error_pod.status == :error

      # Can transition from error back to deploying (retry)
      assert {:ok, deploying} =
               Pod.update_status(error_pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      assert deploying.status == :deploying

      # Can go to running then back to error
      assert {:ok, running} = Pod.update_status(deploying, %{status: :running}, actor: user)

      assert {:ok, error2} =
               Pod.update_status(running, %{status: :error, status_message: "another error"}, actor: user)

      assert error2.status == :error
    end
  end
end
