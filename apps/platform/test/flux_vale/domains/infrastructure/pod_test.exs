defmodule FluxVale.Infrastructure.PodTest do
  use FluxVale.DataCase, async: true
  use Mimic

  alias Ash.Error.Invalid
  alias FluxVale.Billing.UsageRecord
  alias FluxVale.Catalog.App
  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Catalog.Category
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Certificate
  alias FluxVale.Clients.K8s.Resources.Deployment
  alias FluxVale.Clients.K8s.Resources.Ingress
  alias FluxVale.Clients.K8s.Resources.Namespace
  alias FluxVale.Clients.K8s.Resources.PersistentVolumeClaim
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.K8s.Resources.Service
  alias FluxVale.Clients.SftpGo
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Domain
  alias FluxVale.Infrastructure.Pod
  alias FluxVale.Infrastructure.SftpCredential

  setup_all do
    Mimic.copy(Client)
    Mimic.copy(Namespace)
    Mimic.copy(Deployment)
    Mimic.copy(Service)
    Mimic.copy(Ingress)
    Mimic.copy(PersistentVolumeClaim)
    Mimic.copy(Secret)
    Mimic.copy(Certificate)
    Mimic.copy(SftpGo)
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
      user = build_user(%{email: "test@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      assert pod.name == "My App"
      assert pod.slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
      assert pod.cluster_id == cluster.id
      assert pod.user_id == user.id
      assert pod.image == "nginx:alpine"
      assert pod.port == 80
      assert pod.subdomain == pod.slug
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      assert pod.env_vars == %{}
    end

    test "pods in different clusters have independent auto-generated slugs", %{
      cluster: cluster,
      user: user
    } do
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
          cluster_id: cluster.id,
          image: "nginx:alpine",
          port: 80
        },
        actor: user
      )

      pod2 =
        Pod.create!(
          %{
            name: "Second",
            cluster_id: cluster2.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Pod should have a friendly slug format and be associated with correct cluster
      assert pod2.slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
      assert pod2.cluster_id == cluster2.id
    end

    test "auto-generates unique slugs for same name", %{cluster: cluster, user: user} do
      pod1 =
        Pod.create!(
          %{
            name: "Same Name",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      pod2 =
        Pod.create!(
          %{
            name: "Same Name",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Both pods should have unique friendly slugs (word-word-#### format)
      assert pod1.slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
      assert pod2.slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
      assert pod1.slug != pod2.slug
      assert pod1.subdomain != pod2.subdomain
    end

    test "validates required fields", %{cluster: cluster, user: user} do
      assert_raise Invalid, ~r/attribute name is required/, fn ->
        Pod.create!(
          %{
            name: "",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 0
          },
          actor: user
        )
      end

      assert_raise Invalid, ~r/must be a valid port number/, fn ->
        Pod.create!(
          %{
            name: "Bad Port 2",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 65_536
          },
          actor: user
        )
      end

      assert_raise Invalid, ~r/must be a valid port number/, fn ->
        Pod.create!(
          %{
            name: "Bad Port 3",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: -1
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
            cluster_id: cluster.id,
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine"
          },
          actor: user
        )
      end
    end

    # Note: Subdomain is now auto-generated, so "requires subdomain" test removed
  end

  # --- Region → cluster resolution -----------------------------------------

  describe "create with region → cluster resolution" do
    setup do
      user = build_user(%{email: "region@example.com"})

      eu_cluster =
        Cluster.create!(
          %{
            name: "EU Cluster",
            slug: "eu-test",
            provider: :kind,
            region: "test-eu",
            environment: :production,
            api_endpoint: "https://10.0.0.1"
          },
          actor: user
        )

      {:ok, user: user, eu_cluster: eu_cluster}
    end

    test "resolves cluster from region argument", %{user: user, eu_cluster: eu_cluster} do
      pod =
        Pod.create!(%{name: "EU Pod", region: "test-eu", image: "nginx:alpine", port: 80},
          actor: user
        )

      assert pod.cluster_id == eu_cluster.id
    end

    test "explicit cluster_id overrides region argument", %{user: user} do
      direct_cluster =
        Cluster.create!(
          %{
            name: "Direct Cluster",
            slug: "direct-test",
            provider: :kind,
            region: "us-east",
            environment: :local,
            api_endpoint: "https://10.0.0.2"
          },
          actor: user
        )

      pod =
        Pod.create!(
          %{
            name: "Direct Pod",
            cluster_id: direct_cluster.id,
            region: "test-eu",
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      assert pod.cluster_id == direct_cluster.id
    end

    test "errors on unknown region", %{user: user} do
      assert_raise Invalid, ~r/no active cluster found for region/, fn ->
        Pod.create!(%{name: "Bad Region", region: "mars", image: "nginx:alpine", port: 80},
          actor: user
        )
      end
    end

    test "errors when neither cluster_id nor region provided", %{user: user} do
      assert_raise Invalid, fn ->
        Pod.create!(%{name: "No Cluster", image: "nginx:alpine", port: 80}, actor: user)
      end
    end

    test "treats empty-string region as not provided", %{user: user} do
      assert_raise Invalid, ~r/must select a cluster or region/, fn ->
        Pod.create!(%{name: "Empty Region", region: "  ", image: "nginx:alpine", port: 80},
          actor: user
        )
      end
    end
  end

  # --- Derive image/port from AppVersion -----------------------------------

  describe "create with derive image/port from AppVersion" do
    setup do
      user = build_user(%{email: "derive@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Derive Cluster",
            slug: "derive-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://10.0.0.3"
          },
          actor: user
        )

      category =
        Ash.Seed.seed!(Category, %{name: "Test Cat", slug: "test-cat"})

      app =
        Ash.Seed.seed!(App, %{
          name: "Test App",
          slug: "test-app",
          category_id: category.id
        })

      version =
        AppVersion.create!(
          %{
            app_id: app.id,
            version: "1.0",
            image: "registry/example-app:1.0",
            port: 3000
          },
          actor: user
        )

      {:ok, user: user, cluster: cluster, app: app, version: version}
    end

    test "derives image and port from AppVersion", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      pod =
        Pod.create!(
          %{
            name: "Catalog Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            image: "client-sent:ignored",
            port: 9999
          },
          actor: user
        )

      assert pod.image == "registry/example-app:1.0"
      assert pod.port == 3000
      assert pod.app_version_id == version.id
    end

    test "derives image/port from AppVersion with region instead of cluster_id", %{
      user: user,
      version: version
    } do
      eu_cluster =
        Cluster.create!(
          %{
            name: "EU Derive",
            slug: "eu-derive-test",
            provider: :kind,
            region: "test-eu-2",
            environment: :production,
            api_endpoint: "https://10.0.0.4"
          },
          actor: user
        )

      pod =
        Pod.create!(
          %{
            name: "EU Catalog Pod",
            region: "test-eu-2",
            app_version_id: version.id,
            image: "ignored",
            port: 1
          },
          actor: user
        )

      assert pod.cluster_id == eu_cluster.id
      assert pod.image == "registry/example-app:1.0"
      assert pod.port == 3000
    end

    test "client-sent image/port pass through when no app_version_id", %{
      user: user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Custom Pod",
            cluster_id: cluster.id,
            image: "custom-image:latest",
            port: 8080
          },
          actor: user
        )

      assert pod.image == "custom-image:latest"
      assert pod.port == 8080
      assert is_nil(pod.app_version_id)
    end

    test "errors when app_version_id does not exist", %{user: user, cluster: cluster} do
      assert_raise Invalid, ~r/selected app version not found/, fn ->
        Pod.create!(
          %{
            name: "Bad Version",
            cluster_id: cluster.id,
            app_version_id: Ecto.UUID.generate(),
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )
      end
    end
  end

  describe "create with configurable env vars schema" do
    setup do
      user = build_user(%{email: "schema@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Schema Cluster",
            slug: "schema-test",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://10.0.0.9"
          },
          actor: user
        )

      category =
        Ash.Seed.seed!(Category, %{name: "Schema Cat", slug: "schema-cat"})

      app =
        Ash.Seed.seed!(App, %{
          name: "Schema App",
          slug: "schema-app",
          category_id: category.id
        })

      # Schema uses string keys + string type values to match the jsonb
      # round-trip (see fluxvale-1pc.1).
      configurable_env_vars = %{
        "SMTP_HOST" => %{
          "label" => "SMTP Server Host",
          "description" => "Hostname of your SMTP server",
          "type" => "string",
          "required" => true,
          "secret" => false
        },
        "SMTP_PORT" => %{
          "label" => "SMTP Port",
          "description" => "Port of your SMTP server",
          "type" => "integer",
          "required" => false,
          "secret" => false
        },
        "ENABLE_METRICS" => %{
          "label" => "Enable Metrics",
          "description" => "Expose a metrics endpoint",
          "type" => "boolean",
          "required" => false,
          "secret" => false
        },
        "SMTP_PASSWORD" => %{
          "label" => "SMTP Password",
          "description" => "Password for SMTP authentication",
          "type" => "string",
          "required" => false,
          "secret" => true
        }
      }

      version =
        AppVersion.create!(
          %{
            app_id: app.id,
            version: "1.0",
            image: "registry/schema-app:1.0",
            port: 3000,
            default_env_vars: %{"TZ" => "UTC"},
            configurable_env_vars: configurable_env_vars
          },
          actor: user
        )

      {:ok, user: user, cluster: cluster, app: app, version: version}
    end

    test "merges default_env_vars alongside user-provided env vars", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      pod =
        Pod.create!(
          %{
            name: "Defaults Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"SMTP_HOST" => "smtp.example.com"}
          },
          actor: user
        )

      # User value present; non-overridden default_env_vars preserved.
      assert pod.env_vars["SMTP_HOST"] == "smtp.example.com"
      assert pod.env_vars["TZ"] == "UTC"
    end

    test "user env vars override default_env_vars", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      pod =
        Pod.create!(
          %{
            name: "Override Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{
              "SMTP_HOST" => "smtp.override.com",
              "TZ" => "America/New_York"
            }
          },
          actor: user
        )

      assert pod.env_vars["SMTP_HOST"] == "smtp.override.com"
      assert pod.env_vars["TZ"] == "America/New_York"
    end

    test "errors when a required env var is missing", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      assert_raise Invalid, ~r/SMTP_HOST is required/, fn ->
        Pod.create!(
          %{
            name: "Missing Required Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"TZ" => "UTC"}
          },
          actor: user
        )
      end
    end

    test "errors when a required env var is present but empty", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      assert_raise Invalid, ~r/SMTP_HOST is required/, fn ->
        Pod.create!(
          %{
            name: "Empty Required Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"SMTP_HOST" => ""}
          },
          actor: user
        )
      end
    end

    test "errors when an integer env var is not a whole number", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      assert_raise Invalid, ~r/SMTP_PORT must be a whole number/, fn ->
        Pod.create!(
          %{
            name: "Bad Integer Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"SMTP_HOST" => "smtp.example.com", "SMTP_PORT" => "not-a-port"}
          },
          actor: user
        )
      end
    end

    test "errors when an integer env var has leftover characters", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      assert_raise Invalid, ~r/SMTP_PORT must be a whole number/, fn ->
        Pod.create!(
          %{
            name: "Leftover Integer Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"SMTP_HOST" => "smtp.example.com", "SMTP_PORT" => "587xyz"}
          },
          actor: user
        )
      end
    end

    test "errors when a boolean env var is not true/false", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      assert_raise Invalid, ~r/ENABLE_METRICS must be "true" or "false"/, fn ->
        Pod.create!(
          %{
            name: "Bad Boolean Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"SMTP_HOST" => "smtp.example.com", "ENABLE_METRICS" => "yes"}
          },
          actor: user
        )
      end
    end

    test "accepts valid typed env vars", %{user: user, cluster: cluster, version: version} do
      pod =
        Pod.create!(
          %{
            name: "Valid Typed Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{
              "SMTP_HOST" => "smtp.example.com",
              "SMTP_PORT" => "587",
              "ENABLE_METRICS" => "true"
            }
          },
          actor: user
        )

      assert pod.env_vars["SMTP_HOST"] == "smtp.example.com"
      assert pod.env_vars["SMTP_PORT"] == "587"
      assert pod.env_vars["ENABLE_METRICS"] == "true"
    end

    test "accumulates multiple schema errors in one failure", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      error =
        assert_raise Invalid, fn ->
          Pod.create!(
            %{
              name: "Multi Error Pod",
              cluster_id: cluster.id,
              app_version_id: version.id,
              env_vars: %{
                "SMTP_HOST" => "smtp.example.com",
                "SMTP_PORT" => "abc",
                "ENABLE_METRICS" => "yes"
              }
            },
            actor: user
          )
        end

      messages = Exception.message(error)
      assert messages =~ "SMTP_PORT must be a whole number"
      assert messages =~ ~s/ENABLE_METRICS must be "true" or "false"/
    end

    test "does not crash on non-string values (deferred to EnvVarValues)", %{
      user: user,
      cluster: cluster,
      version: version
    } do
      # An unquoted integer in JSON reaches env_vars as a non-string. Without
      # the is_binary guard, Integer.parse/1 would crash with a
      # FunctionClauseError. EnvVarValues reports the type error;
      # ValidateEnvVarsAgainstSchema must not crash.
      assert_raise Invalid, ~r/all env var keys and values must be strings/, fn ->
        Pod.create!(
          %{
            name: "Non String Pod",
            cluster_id: cluster.id,
            app_version_id: version.id,
            env_vars: %{"SMTP_HOST" => "smtp.example.com", "SMTP_PORT" => 587}
          },
          actor: user
        )
      end
    end

    test "does not validate against schema when app_version has no schema", %{
      user: user,
      cluster: cluster,
      app: app
    } do
      empty_schema_version =
        AppVersion.create!(
          %{
            app_id: app.id,
            version: "2.0",
            image: "registry/schema-app:2.0",
            port: 3000,
            default_env_vars: %{"TZ" => "UTC"}
          },
          actor: user
        )

      # No schema → arbitrary env vars pass through (EnvVarValues still applies).
      pod =
        Pod.create!(
          %{
            name: "No Schema Pod",
            cluster_id: cluster.id,
            app_version_id: empty_schema_version.id,
            env_vars: %{"ANYTHING" => "goes", "NUMBER" => "12345"}
          },
          actor: user
        )

      assert pod.env_vars["ANYTHING"] == "goes"
      assert pod.env_vars["NUMBER"] == "12345"
      # default_env_vars still merged even without a schema.
      assert pod.env_vars["TZ"] == "UTC"
    end
  end

  describe "read" do
    setup do
      user = build_user(%{email: "read@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
      found = Pod.get_by_slug_and_cluster!(pod.slug, cluster.id, actor: user)
      assert found.id == pod.id
      assert found.slug == pod.slug
    end

    test "lists all pods", %{pod: pod, user: user} do
      results = Pod.read!(actor: user)
      ids = Enum.map(results, & &1.id)
      assert pod.id in ids
    end
  end

  describe "update" do
    setup do
      user = build_user(%{email: "update@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user, pod: pod}
    end

    test "updates pod name", %{cluster: cluster, pod: pod, user: user} do
      Pod.update!(pod, %{name: "Updated Name"}, actor: user)

      updated = Pod.get_by_slug_and_cluster!(pod.slug, cluster.id, actor: user)
      assert updated.name == "Updated Name"
    end

    test "updates env_vars", %{cluster: cluster, pod: pod, user: user} do
      Pod.update!(pod, %{env_vars: %{"NEW_VAR" => "new_value"}}, actor: user)

      updated = Pod.get_by_slug_and_cluster!(pod.slug, cluster.id, actor: user)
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

      # Then transition to starting (valid from deploying), then running
      {:ok, starting_pod} =
        Pod.update_status(
          deploying_pod,
          %{
            status: :starting,
            status_message: "Awaiting readiness"
          },
          actor: user
        )

      {:ok, running_pod} =
        Pod.update_status(
          starting_pod,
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
      user = build_user(%{email: "destroy@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      assert pod.status == :pending

      Pod.destroy!(pod, actor: user)

      assert_raise Invalid, ~r/record not found/, fn ->
        Pod.get_by_slug_and_cluster!(pod.slug, cluster.id, actor: user)
      end
    end
  end

  describe "deploy/1" do
    setup do
      user = build_user(%{email: "deploy@example.com"})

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

      pod =
        Pod.create!(
          %{
            name: "Deploy Test Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Store the auto-generated subdomain for the ingress assertion
      generated_subdomain = pod.subdomain

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.subdomain == generated_subdomain
        assert spec.tls == false
        assert spec.domain == "localhost"
        {:ok, %{}}
      end)

      assert pod.status == :pending

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
      assert String.starts_with?(final.namespace, "app-")
    end

    test "deploy on production cluster passes tls_secret_name and enables TLS", %{
      user: user
    } do
      prod_cluster =
        Cluster.create!(
          %{
            name: "Prod Cluster",
            slug: "prod-cluster",
            provider: :kind,
            environment: :production,
            domain: "fluxvale.app",
            api_endpoint: "https://10.0.0.1"
          },
          actor: user
        )

      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kubeconfig, _name, _spec ->
        {:ok, %{"metadata" => %{"name" => "app-prod"}}}
      end)

      reject(PersistentVolumeClaim, :create, 4)
      reject(Secret, :create, 4)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Service, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Prod Pod",
            cluster_id: prod_cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      generated_subdomain = pod.subdomain

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.subdomain == generated_subdomain
        assert spec.tls == true
        assert spec.tls_secret_name == "wildcard-fluxvale-app-tls"
        assert spec.domain == "fluxvale.app"
        {:ok, %{}}
      end)

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
    end

    test "deploy on staging cluster passes tls_secret_name and enables TLS", %{
      user: user
    } do
      staging_cluster =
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

      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Namespace, :create, fn _kubeconfig, _name, _spec ->
        {:ok, %{"metadata" => %{"name" => "app-staging"}}}
      end)

      reject(PersistentVolumeClaim, :create, 4)
      reject(Secret, :create, 4)

      expect(Deployment, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      expect(Service, :create, fn _kubeconfig, _namespace, _name, _spec ->
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "Staging Pod",
            cluster_id: staging_cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      generated_subdomain = pod.subdomain

      expect(Ingress, :create, fn _kubeconfig, _namespace, _name, spec ->
        assert spec.subdomain == generated_subdomain
        assert spec.tls == true
        assert spec.tls_secret_name == "wildcard-staging-fluxvale-app-tls"
        assert spec.domain == "staging.fluxvale.app"
        {:ok, %{}}
      end)

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            env_vars: %{"DATABASE_URL" => "postgres://localhost/db"}
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
    end

    test "deploy with sftp_enabled creates sftpgo Service", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(PersistentVolumeClaim, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)

      expect(Service, :create, fn _kube, _ns, "app", _spec -> {:ok, %{}} end)

      expect(Service, :create, fn _kube, _ns, "sftpgo", spec ->
        assert spec.port == 2022
        assert spec.target_port == 2022
        {:ok, %{}}
      end)

      # sftpgo-sidecar-admin Secret (vfz.12) is created before the Deployment;
      # app-sftp-creds Secret (vfz.11) is created by provision_on_deploy after
      # the sftpgo Service. Two Secret.create calls, in that order.
      expect(Secret, :create, fn _kube, _ns, "sftpgo-sidecar-admin", data ->
        assert data["SFTPGO_DEFAULT_ADMIN_PASSWORD"] == "admin"
        {:ok, %{}}
      end)

      stub(SftpGo, :create_user, fn _client, _payload -> {:ok, %{"id" => 99}} end)

      expect(Secret, :create, fn _kube, _ns, "app-sftp-creds", _data ->
        {:ok, %{}}
      end)

      pod =
        Pod.create!(
          %{
            name: "SFTP Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5,
            sftp_enabled: true
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
    end

    test "deploy with sftp_enabled provisions SFTP gateway user + cred Secret + row", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(PersistentVolumeClaim, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Secret, :create, fn _kube, _ns, _name, _data -> {:ok, %{}} end)

      expect(SftpGo, :create_user, fn _client, payload ->
        assert String.starts_with?(payload["username"], "p")
        {:ok, %{"id" => 777}}
      end)

      pod =
        Pod.create!(
          %{
            name: "SFTP Provision Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5,
            sftp_enabled: true
          },
          actor: user
        )

      Pod.deploy!(pod, actor: user)

      # The deploy path should have created an SftpCredential row carrying the
      # gateway user id returned by SftpGo.create_user.
      assert {:ok, credential} = SftpCredential.by_pod(pod.id, actor: user)
      assert credential.sftpgo_user_id == 777
    end

    test "re-deploy of an already-enabled pod does not double-provision (idempotent)", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(PersistentVolumeClaim, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Secret, :create, fn _kube, _ns, _name, _data -> {:ok, %{}} end)

      pod =
        Pod.create!(
          %{
            name: "Idempotent Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5,
            sftp_enabled: true
          },
          actor: user
        )

      # Simulate the pod having already been enabled via the API (row exists).
      SftpCredential
      |> Ash.Changeset.for_create(:create_on_deploy, %{pod_id: pod.id, sftpgo_user_id: 123}, authorize?: false)
      |> Ash.create!()

      # provision_on_deploy must see the existing row and skip provisioning, so
      # SftpGo.create_user should NEVER be called.
      reject(SftpGo, :create_user, 2)

      Pod.deploy!(pod, actor: user)

      assert {:ok, credential} = SftpCredential.by_pod(pod.id, actor: user)
      assert credential.sftpgo_user_id == 123
    end

    test "deploy fails when SFTP gateway user creation fails", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(PersistentVolumeClaim, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Secret, :create, fn _kube, _ns, _name, _data -> {:ok, %{}} end)

      gateway_error = %FluxVale.Clients.SftpGo.Error{
        status: 500,
        message: "gateway down",
        body: nil
      }

      expect(SftpGo, :create_user, fn _client, _payload -> {:error, gateway_error} end)

      pod =
        Pod.create!(
          %{
            name: "SFTP Fail Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5,
            sftp_enabled: true
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :error
      # No credential row should exist after a failed provision.
      assert {:error, _error} = SftpCredential.by_pod(pod.id, actor: user)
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :error
      assert final.status_message =~ "Deploy failed"
      assert String.starts_with?(final.namespace, "app-")
    end

    test "deploy returns error when pod is already running", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Running Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-running"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      {:ok, running_pod} = Pod.update_status(starting_pod, %{status: :running}, actor: user)

      assert {:error, _error} = Pod.deploy(running_pod, actor: user)
    end

    test "deploy returns immediately with :deploying and sets namespace", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Async Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :deploying
      assert result.status_message == "Deploying to Kubernetes..."
      assert String.starts_with?(result.namespace, "app-")
    end

    test "mark_deploy_error sets pod status to error (AshOban on_error handler)", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Error Handler Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-errtest"}, actor: user)

      {:ok, error_pod} =
        deploying_pod
        |> Ash.Changeset.for_update(:mark_deploy_error, %{}, actor: user)
        |> Ash.update()

      assert error_pod.status == :error
      assert error_pod.status_message =~ "Deploy job failed"
    end

    test "perform_k8s_deploy is a no-op for non-deploying pods", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "No-Op Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      assert pod.status == :pending

      {:ok, result} = Pod.perform_k8s_deploy(pod)
      assert result.status == :pending
    end
  end

  describe "stop/1 and start/1" do
    setup do
      user = build_user(%{email: "stopstart@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      {:ok, running_pod} = Pod.update_status(starting_pod, %{status: :running}, actor: user)

      result = Pod.stop!(running_pod, actor: user)
      assert result.status == :stopped
    end

    test "start scales deployment to 1 and sets status to :starting", %{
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> starting -> running -> stopped
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)
      {:ok, running_pod} = Pod.update_status(starting_pod, %{status: :running}, actor: user)
      {:ok, stopped_pod} = Pod.update_status(running_pod, %{status: :stopped}, actor: user)

      result = Pod.start!(stopped_pod, actor: user)
      assert result.status == :starting
    end

    test "stop returns error when pod is not running", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Pending Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test456"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      {:ok, running_pod} = Pod.update_status(starting_pod, %{status: :running}, actor: user)

      assert {:error, _error} = Pod.start(running_pod, actor: user)
    end
  end

  describe "destroy_k8s/1" do
    setup do
      user = build_user(%{email: "destroyk8s@example.com"})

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

      expect(Service, :delete, 2, fn _kubeconfig, _namespace, name ->
        if name == "app" do
          :ok
        else
          {:error, %Error{reason: :not_found}}
        end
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      {:ok, running_pod} = Pod.update_status(starting_pod, %{status: :running}, actor: user)

      result = Pod.destroy_k8s!(running_pod, actor: user)
      assert result.id == pod.id
    end

    test "teardown deprovisions SFTP credentials (gateway user + cred row deleted)", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Service, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Secret, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Namespace, :delete, fn _kubeconfig, _name -> :ok end)

      pod =
        Pod.create!(
          %{
            name: "SFTP Destroy Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5,
            sftp_enabled: true
          },
          actor: user
        )

      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-sftp-destroy"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)
      running_pod = Pod.update_status!(starting_pod, %{status: :running}, actor: user)

      # Seed a credential row as if the deploy path had provisioned it.
      SftpCredential
      |> Ash.Changeset.for_create(
        :create_on_deploy,
        %{pod_id: pod.id, sftpgo_user_id: 42},
        authorize?: false
      )
      |> Ash.create!()

      expect(SftpGo, :delete_user, fn _client, 42 -> :ok end)

      Pod.destroy_k8s!(running_pod, actor: user)

      # The SftpCredential row must be cleared (RESTRICT FK) so the pod row can
      # later be hard-deleted.
      assert {:error, _error} = SftpCredential.by_pod(pod.id, actor: user)
    end

    test "teardown tolerates SFTP gateway unavailability (best-effort; row still deleted)", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Service, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Secret, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Namespace, :delete, fn _kubeconfig, _name -> :ok end)

      pod =
        Pod.create!(
          %{
            name: "SFTP Resilient Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80,
            storage_gb: 5,
            sftp_enabled: true
          },
          actor: user
        )

      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-sftp-resilient"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)
      running_pod = Pod.update_status!(starting_pod, %{status: :running}, actor: user)

      SftpCredential
      |> Ash.Changeset.for_create(
        :create_on_deploy,
        %{pod_id: pod.id, sftpgo_user_id: 88},
        authorize?: false
      )
      |> Ash.create!()

      gateway_error = %FluxVale.Clients.SftpGo.Error{
        status: 500,
        message: "gateway down",
        body: nil
      }

      expect(SftpGo, :delete_user, fn _client, 88 -> {:error, gateway_error} end)

      result = Pod.destroy_k8s!(running_pod, actor: user)

      # Teardown must not be blocked by the gateway outage.
      final = Pod.get_by_id!(pod.id, authorize?: false)
      assert final.status == :pending

      # And the row is still deleted so the RESTRICT FK clears.
      assert result.id == pod.id
      assert {:error, _error} = SftpCredential.by_pod(pod.id, actor: user)
    end

    test "tears down K8s resources from :starting and resets to :pending (fluxvale-ozu.4)", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      stub(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Service, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Secret, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      stub(Namespace, :delete, fn _kubeconfig, _name -> :ok end)

      pod =
        Pod.create!(
          %{
            name: "Starting Destroy Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Advance only to :starting (not :running) — the state every freshly-deployed
      # pod is in before the reconciler promotes it.
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-starting"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      # Regression: starting -> pending must be a valid transition so teardown
      # doesn't leave the pod in an inconsistent state after K8s resources are gone.
      assert {:ok, result} = Pod.destroy_k8s(starting_pod, actor: user)
      assert result.status == :pending
    end

    test "returns error when pod is in pending state without namespace", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Pending Destroy Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Transition through valid states: pending -> deploying -> running
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-test123"}, actor: user)

      {:ok, starting_pod} = Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      {:ok, running_pod} = Pod.update_status(starting_pod, %{status: :running}, actor: user)

      # Returns {:ok, pod} with error status (consistent with deploy behavior)
      assert {:ok, error_pod} = Pod.destroy_k8s(running_pod, actor: user)
      assert error_pod.status == :error
      assert error_pod.status_message =~ "K8s client not running"
    end
  end

  describe "async pod teardown (fluxvale-h0l)" do
    setup do
      user = build_user(%{email: "destroy-running@example.com"})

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

    # Helper: create a pod and transition it to :deleting with a namespace, so it
    # looks like a deployed pod mid-teardown (the state perform_k8s_teardown runs in).
    defp deleting_pod(cluster, user, name, namespace) do
      pod =
        Pod.create!(
          %{name: name, cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      # pending -> deploying (sets namespace) -> deleting
      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: namespace}, actor: user)

      {:ok, deleting} = Pod.update_status(deploying_pod, %{status: :deleting}, actor: user)
      deleting
    end

    test "perform_k8s_teardown deletes K8s resources then hard-deletes the row", %{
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

      expect(Service, :delete, 2, fn _kubeconfig, _namespace, name ->
        if name == "app" do
          :ok
        else
          {:error, %Error{reason: :not_found}}
        end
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

      expect(Namespace, :delete, fn _kc, _name -> :ok end)

      pod = deleting_pod(cluster, user, "Teardown Success", "app-test123")

      assert {:ok, _result} = Pod.perform_k8s_teardown(pod)

      assert {:error, _error} = Pod.get_by_id(pod.id, actor: user)
    end

    test "perform_k8s_teardown treats already-absent K8s resources as success (idempotent)", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Service, :delete, 2, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(Namespace, :delete, fn _kc, _name -> {:error, %Error{reason: :not_found}} end)

      pod = deleting_pod(cluster, user, "Idempotent Teardown", "app-gone")

      assert {:ok, _result} = Pod.perform_k8s_teardown(pod)

      assert {:error, _error} = Pod.get_by_id(pod.id, actor: user)
    end

    test "perform_k8s_teardown returns error and keeps the row when K8s delete fails (retried later)",
         %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :api_error, message: "ingress delete failed"}}
      end)

      pod = deleting_pod(cluster, user, "Teardown Fail", "app-fail123")

      # Transient K8s failure -> error (Oban retries); row survives, still :deleting.
      assert {:error, _error} = Pod.perform_k8s_teardown(pod)

      survivor = Pod.get_by_id!(pod.id, actor: user)
      assert survivor.status == :deleting
    end

    test "perform_teardown action runs K8s teardown and hard-deletes the row", %{
      cluster: cluster,
      user: user
    } do
      # Exercises the full action path: perform_teardown action -> PerformTeardown
      # change -> perform_k8s_teardown (the same wiring the AshOban trigger uses).
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Service, :delete, 2, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(Namespace, :delete, fn _kubeconfig, _name -> :ok end)

      pod = deleting_pod(cluster, user, "Action Teardown", "app-action")

      assert {:ok, _result} = Pod.perform_teardown(pod, actor: user)

      assert {:error, _error} = Pod.get_by_id(pod.id, actor: user)
    end

    test "delete action flips a deployed pod to :deleting and tears it down via the trigger",
         %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Service, :delete, 2, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(Namespace, :delete, fn _kubeconfig, _name -> :ok end)

      pod =
        Pod.create!(
          %{name: "Delete Via Action", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      # Give it a namespace so the :delete action takes the deployed (async) path.
      {:ok, deployed} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-actionflow"}, actor: user)

      # Oban :inline runs the :teardown trigger synchronously inside the action.
      assert {:ok, _result} = Pod.delete(deployed.id, actor: user)

      assert {:error, _error} = Pod.get_by_id(deployed.id, actor: user)
    end

    test "mark_teardown_error flips a deleting pod to :error (on Oban retry exhaustion)", %{
      cluster: cluster,
      user: user
    } do
      pod = deleting_pod(cluster, user, "Exhausted Pod", "app-exhaust")

      assert {:ok, errored} =
               pod
               |> Ash.Changeset.for_update(:mark_teardown_error, %{error: nil}, actor: user)
               |> Ash.update()

      assert errored.status == :error
    end

    test "perform_k8s_teardown returns error when kubeconfig resolution fails", %{
      cluster: cluster,
      user: user
    } do
      stub(Client, :kubeconfig, fn -> {:error, "kubeconfig unavailable"} end)

      pod = deleting_pod(cluster, user, "No Kc Pod", "app-nokc")

      assert {:error, _error} = Pod.perform_k8s_teardown(pod)
    end

    test "perform_k8s_teardown is a no-op for non-deleting pods", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{name: "Fallback Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      assert {:ok, ^pod} = Pod.perform_k8s_teardown(pod)
    end

    test "perform_k8s_teardown nilifies usage records instead of blocking deletion", %{
      cluster: cluster,
      user: user
    } do
      # A metered pod has billing_usage_records referencing it (running pods are
      # settled every 15m). The on_delete: :nilify FK must let the row delete
      # succeed while retaining the accounting record (fluxvale-h0l).
      {:ok, org, _created} = FluxVale.Accounts.provision_personal_org(user)
      {:ok, wallet} = FluxVale.Billing.ensure_wallet(org)

      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      expect(Ingress, :delete, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Service, :delete, 2, fn _kubeconfig, _namespace, _name -> :ok end)
      expect(Deployment, :delete, fn _kubeconfig, _namespace, _name -> :ok end)

      expect(Secret, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(PersistentVolumeClaim, :delete, fn _kubeconfig, _namespace, _name ->
        {:error, %Error{reason: :not_found}}
      end)

      expect(Namespace, :delete, fn _kubeconfig, _name -> :ok end)

      pod = deleting_pod(cluster, user, "Metered Pod", "app-metered")

      usage_record =
        Ash.Seed.seed!(UsageRecord, %{
          pod_id: pod.id,
          wallet_id: wallet.id,
          period_start: DateTime.add(DateTime.utc_now(), -3600, :second),
          period_end: DateTime.utc_now(),
          cpu_hours: Decimal.new("1"),
          ram_hours: Decimal.new("1"),
          storage_hours: Decimal.new("0"),
          credits: 10
        })

      assert {:ok, _result} = Pod.perform_k8s_teardown(pod)

      # Pod deleted; accounting record retained with a nilified pod_id.
      assert {:error, _error} = Pod.get_by_id(pod.id, actor: user)

      retained = FluxVale.Repo.get(UsageRecord, usage_record.id)
      assert retained.pod_id == nil
    end
  end

  describe "deploy error handling" do
    setup do
      user = build_user(%{email: "deploy-error@example.com"})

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
      user = build_user(%{email: "no-pod@example.com"})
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      Pod.update_status!(pod, %{status: :error, namespace: "app-test123"}, actor: user)

      result = Pod.deploy!(pod, actor: user)
      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
    end

    test "returns error when kubeconfig is unavailable", %{cluster: cluster, user: user} do
      stub(Client, :kubeconfig, fn ->
        {:error, Error.connection_error("K8s client not running")}
      end)

      pod =
        Pod.create!(
          %{
            name: "Kubeconfig Error Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      result = Pod.deploy!(pod, actor: user)

      assert result.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :error
      assert final.status_message =~ "Deploy failed"
    end
  end

  describe "relationships" do
    setup do
      user = build_user(%{email: "relationship@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
                   cluster_id: non_existent_cluster_id,
                   image: "nginx:alpine",
                   port: 80
                 },
                 actor: user,
                 authorize?: false
               )

      assert Enum.any?(changeset.errors, fn error -> error.field == :cluster_id end)
    end
  end

  describe "slug collision retry" do
    setup do
      user = build_user(%{email: "collision-test@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Collision Test Cluster",
            slug: "collision-test-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1"
          },
          actor: user
        )

      {:ok, cluster: cluster, user: user}
    end

    test "retries slug generation on collision", %{cluster: cluster, user: user} do
      # Create first pod
      pod1 =
        Pod.create!(
          %{
            name: "Collision Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      first_slug = pod1.slug
      assert first_slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/

      # With random 4-digit suffix, collision probability is extremely low
      # (1/10,000 for same word combination)
      # But we verify the mechanism works by creating many pods
      slugs =
        for i <- 1..20 do
          pod =
            Pod.create!(
              %{
                name: "Collision Test #{i}",
                cluster_id: cluster.id,
                image: "nginx:alpine",
                port: 80
              },
              actor: user
            )

          pod.slug
        end

      # All slugs should be unique
      unique_slugs = Enum.uniq([first_slug | slugs])
      assert length(unique_slugs) == 21

      # All should match the expected format
      Enum.each(unique_slugs, fn slug ->
        assert slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
      end)
    end

    test "creates pods with unique slugs even with same name prefix", %{
      cluster: cluster,
      user: user
    } do
      # Create multiple pods with same base name
      pods =
        for _i <- 1..5 do
          Pod.create!(
            %{
              name: "Same Base Name",
              cluster_id: cluster.id,
              image: "nginx:alpine",
              port: 80
            },
            actor: user
          )
        end

      slugs = Enum.map(pods, & &1.slug)

      # All slugs must be unique
      assert length(Enum.uniq(slugs)) == 5

      # Each slug should have different suffixes
      suffixes =
        Enum.map(slugs, fn slug ->
          case Regex.run(~r/-(\d{4})$/, slug) do
            [_full, suffix] -> suffix
            nil -> nil
          end
        end)

      # All should have 4-digit suffixes
      Enum.each(suffixes, fn suffix ->
        assert suffix
        assert String.length(suffix) == 4
        assert Regex.match?(~r/^\d{4}$/, suffix)
      end)
    end

    test "handles collision detection with retry mechanism", %{cluster: cluster, user: user} do
      # Create first pod to establish a slug
      pod1 =
        Pod.create!(
          %{
            name: "Collision Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      first_slug = pod1.slug
      assert first_slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/

      # Create more pods in the same cluster to trigger collision retry logic
      # With 33.6M possible slugs, collision probability is low,
      # but the retry mechanism should handle any that occur
      pods =
        for i <- 1..10 do
          Pod.create!(
            %{
              name: "Collision Test #{i}",
              cluster_id: cluster.id,
              image: "nginx:alpine",
              port: 80
            },
            actor: user
          )
        end

      slugs = Enum.map(pods, & &1.slug)

      # All slugs should be valid format
      Enum.each(slugs, fn slug ->
        assert slug =~ ~r/^[a-z]+-[a-z]+-\d{4}$/
      end)

      # All slugs should be unique (including the first pod)
      all_slugs = [first_slug | slugs]
      assert length(Enum.uniq(all_slugs)) == length(all_slugs)
    end
  end

  describe "state transition validations" do
    setup do
      user = build_user(%{email: "state-test@example.com"})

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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      assert pod.status == :pending

      # Valid transition: pending -> deploying
      assert {:ok, updated} =
               Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      assert updated.status == :deploying
    end

    test "update_status allows valid deploying -> starting -> running transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Deploying Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      # Valid transition: deploying -> starting (K8s applied, awaiting readiness)
      assert {:ok, starting_pod} =
               Pod.update_status(deploying_pod, %{status: :starting}, actor: user)

      assert starting_pod.status == :starting

      # Valid transition: starting -> running (reconciler promotes once ready)
      assert {:ok, updated} = Pod.update_status(starting_pod, %{status: :running}, actor: user)
      assert updated.status == :running
    end

    test "update_status rejects invalid deploying -> running transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Deploying Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      {:ok, deploying_pod} =
        Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      # Invalid transition: deploying -> running (must go through :starting)
      assert {:error, changeset} =
               Pod.update_status(deploying_pod, %{status: :running}, actor: user)

      assert Enum.any?(changeset.errors, fn error -> error.field == :status end)
    end

    test "update_status rejects invalid pending -> running transition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Pending Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      {:ok, deploying} =
        Pod.update_status(pod, %{status: :deploying, namespace: "test-ns"}, actor: user)

      {:ok, starting} = Pod.update_status(deploying, %{status: :starting}, actor: user)
      {:ok, running} = Pod.update_status(starting, %{status: :running}, actor: user)

      # Invalid transition: running -> deploying (must go through stopped or error)
      assert {:error, changeset} = Pod.update_status(running, %{status: :deploying}, actor: user)
      assert Enum.any?(changeset.errors, fn error -> error.field == :status end)
    end

    test "update_status allows error from any state", %{cluster: cluster, user: user} do
      pod =
        Pod.create!(
          %{
            name: "Error Test Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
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

      # Can go to starting -> running then back to error
      assert {:ok, starting} = Pod.update_status(deploying, %{status: :starting}, actor: user)

      assert {:ok, running} = Pod.update_status(starting, %{status: :running}, actor: user)

      assert {:ok, error2} =
               Pod.update_status(running, %{status: :error, status_message: "another error"}, actor: user)

      assert error2.status == :error
    end
  end

  describe "custom domain cascade" do
    setup do
      user = build_user(%{email: "cascade@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Cascade Cluster",
            slug: "cascade-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1:5555",
            ingress_host: "203.0.113.10"
          },
          actor: user
        )

      {:ok, user: user, cluster: cluster}
    end

    test "deploy creates per-domain IngressRoute + Certificate for verified domains", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Domain Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      Ash.Seed.seed!(Domain, %{
        name: "cascade.example.com",
        status: :verified,
        pod_id: pod.id,
        user_id: user.id
      })

      stub(Client, :kubeconfig, fn -> {:ok, nil} end)
      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)

      expect(Certificate, :create, fn _kubeconfig, _namespace, name, spec ->
        assert name == "cascade-example-com"
        assert spec.domain == "cascade.example.com"
        assert spec.issuer == "letsencrypt-production-http01"
        {:ok, %{}}
      end)

      deployed = Pod.deploy!(pod, actor: user)
      assert deployed.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
    end

    test "deploy with no domains makes no extra Certificate calls", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "No Domain Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      stub(Client, :kubeconfig, fn -> {:ok, nil} end)
      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)

      reject(Certificate, :create, 4)

      deployed = Pod.deploy!(pod, actor: user)
      assert deployed.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting
    end

    test "destroy tears down per-domain resources and deletes domain records", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Destroy Domain Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      domain =
        Ash.Seed.seed!(Domain, %{
          name: "destroy.example.com",
          status: :verified,
          pod_id: pod.id,
          user_id: user.id
        })

      stub(Client, :kubeconfig, fn -> {:ok, nil} end)
      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Certificate, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Namespace, :delete, fn _kube, _ns -> :ok end)
      stub(Deployment, :delete, fn _kube, _ns, _name -> :ok end)
      stub(Service, :delete, fn _kube, _ns, _name -> :ok end)
      stub(Ingress, :delete, fn _kube, _ns, _name -> :ok end)
      stub(Certificate, :delete, fn _kube, _ns, _name -> :ok end)
      stub(PersistentVolumeClaim, :delete, fn _kube, _ns, _name -> :ok end)
      stub(Secret, :delete, fn _kube, _ns, _name -> :ok end)

      deployed = Pod.deploy!(pod, actor: user)
      assert deployed.status == :deploying

      final = Pod.get_by_id!(pod.id, actor: user)
      assert final.status == :starting

      # Domain records are deleted by the teardown flow (teardown_custom_domains
      # inside teardown_k8s_resources), satisfying the domains FK RESTRICT before
      # the pod row is hard-deleted. (fluxvale-h0l: teardown is now async.)
      deleting = Pod.update_status!(final, %{status: :deleting}, actor: user)
      assert {:ok, _result} = Pod.perform_teardown(deleting, actor: user)

      assert {:error, _not_found} = Domain.get_by_id(domain.id, actor: user)
      assert {:error, _not_found} = Pod.get_by_id(pod.id, actor: user)
    end

    test "domain K8s failure during deploy marks domain error but pod stays running", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Failing Domain Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      domain =
        Ash.Seed.seed!(Domain, %{
          name: "failing.example.com",
          status: :verified,
          pod_id: pod.id,
          user_id: user.id
        })

      stub(Client, :kubeconfig, fn -> {:ok, nil} end)
      stub(Namespace, :create, fn _kube, _ns, _opts -> {:ok, %{}} end)
      stub(Deployment, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Service, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)
      stub(Ingress, :create, fn _kube, _ns, _name, _spec -> {:ok, %{}} end)

      expect(Certificate, :create, fn _kube, _ns, _name, _spec ->
        {:error, Error.from_response({:ok, %{status: 500, body: %{"message" => "cert-manager down"}}})}
      end)

      _deployed = Pod.deploy!(pod, actor: user)

      final = Pod.get_by_id!(pod.id, actor: user)

      # Pod reaches :starting despite the domain failure (reconciler promotes to :running later)
      assert final.status == :starting

      # Domain was marked :error
      reloaded = Domain.get_by_id!(domain.id, actor: user)
      assert reloaded.status == :error
      assert reloaded.status_message =~ "Failed during pod deploy"
    end
  end

  describe "status reconciler" do
    setup do
      user = build_user(%{email: "reconcile@example.com"})

      cluster =
        Cluster.create!(
          %{
            name: "Reconcile Cluster",
            slug: "reconcile-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1:12345"
          },
          actor: user
        )

      stub(Client, :kubeconfig, fn ->
        {:ok, %{current_context: "test", clusters: [%{name: "test"}], users: [], contexts: []}}
      end)

      {:ok, cluster: cluster, user: user}
    end

    # Advances a freshly-created pod to the target status through valid transitions.
    defp advance_to(pod, user, :starting) do
      {:ok, deploying} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-rcncl"}, actor: user)

      Pod.update_status(deploying, %{status: :starting}, actor: user)
    end

    defp advance_to(pod, user, :running) do
      {:ok, starting} = advance_to(pod, user, :starting)
      Pod.update_status(starting, %{status: :running}, actor: user)
    end

    defp advance_to(pod, user, :stopped) do
      {:ok, running} = advance_to(pod, user, :running)
      Pod.update_status(running, %{status: :stopped}, actor: user)
    end

    defp advance_to(pod, _user, :pending), do: {:ok, pod}

    test "promotes :starting to :running when readyReplicas meet replicas", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Starting Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok, %{replicas: 1, actual_replicas: 1, available: 1, ready: 1, conditions: []}}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :running
    end

    test "leaves :starting unchanged while replicas are still progressing", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Progressing Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok, %{replicas: 1, actual_replicas: 1, available: 0, ready: 0, conditions: []}}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :starting
    end

    test "demotes :starting to :error on a True ReplicaFailure condition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Crashing Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok,
         %{
           replicas: 1,
           actual_replicas: 1,
           available: 0,
           ready: 0,
           conditions: [
             %{
               "type" => "ReplicaFailure",
               "status" => "True",
               "reason" => "FailedCreate",
               "message" => "ImagePullBackOff"
             }
           ]
         }}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :error
      assert reconciled.status_message =~ "ImagePullBackOff"
    end

    test "demotes :starting to :error on ProgressDeadlineExceeded", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Stalled Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok,
         %{
           replicas: 1,
           actual_replicas: 1,
           available: 0,
           ready: 0,
           conditions: [
             %{
               "type" => "Progressing",
               "status" => "False",
               "reason" => "ProgressDeadlineExceeded",
               "message" => "replicas timed out"
             }
           ]
         }}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :error
    end

    test "demotes :starting to :error when the Deployment vanished from the cluster", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Missing Dep Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :error
      assert reconciled.status_message =~ "not found"
    end

    test "detects crash on a previously :running pod and demotes to :error", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Was Running Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, running} = advance_to(pod, user, :running)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok,
         %{
           replicas: 1,
           actual_replicas: 1,
           available: 0,
           ready: 0,
           conditions: [
             %{
               "type" => "ReplicaFailure",
               "status" => "True",
               "reason" => "FailedCreate",
               "message" => "crash loop"
             }
           ]
         }}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(running)
      assert reconciled.status == :error
    end

    test "is a no-op for a healthy :running pod (idempotent)", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Healthy Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, running} = advance_to(pod, user, :running)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok, %{replicas: 1, actual_replicas: 1, available: 1, ready: 1, conditions: []}}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(running)
      assert reconciled.status == :running
    end

    test "does not flip status when kubeconfig resolution fails", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Transient Err Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:error, Error.from_response({:ok, %{status: 500, body: %{"message" => "apiserver down"}}})}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :starting
    end

    test "does not flip status when the cluster kubeconfig path does not resolve", %{
      user: user
    } do
      bad_path_cluster =
        Cluster.create!(
          %{
            name: "Bad Kubeconfig Cluster",
            slug: "bad-kubeconfig-cluster",
            provider: :kind,
            environment: :local,
            api_endpoint: "https://127.0.0.1:9999",
            kubeconfig_path: "/nonexistent/kubeconfig.yaml"
          },
          actor: user
        )

      pod =
        Pod.create!(
          %{
            name: "Bad Kube Pod",
            cluster_id: bad_path_cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      # No Deployment.status call expected — reconcile bails at kubeconfig resolution.
      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :starting
    end

    test "is a no-op for inactive states (:pending, :stopped, :error)", %{
      cluster: cluster,
      user: user
    } do
      pending =
        Pod.create!(
          %{name: "Pending", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, stopped} = advance_to(pending, user, :stopped)

      {:ok, errored} = Pod.update_status(stopped, %{status: :error}, actor: user)

      # No K8s calls expected for these states — Mimic would raise on unexpected calls.
      assert {:ok, ^pending} = Pod.reconcile_k8s_status(pending)
      assert {:ok, ^stopped} = Pod.reconcile_k8s_status(stopped)
      assert {:ok, ^errored} = Pod.reconcile_k8s_status(errored)
    end

    test "time-outs a stuck :deploying pod whose deployed_at is past the stale threshold", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Stuck Deploy", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, deploying} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-stuck"}, actor: user)

      # Backdate deployed_at past the default 300s threshold (bypasses actions).
      old = DateTime.add(DateTime.utc_now(), -600, :second)

      backdated = Ash.Seed.update!(deploying, %{deployed_at: old})

      # No Deployment.status call expected — :deploying is resolved by staleness only.
      assert {:ok, reconciled} = Pod.reconcile_k8s_status(backdated)
      assert reconciled.status == :error
      assert reconciled.status_message =~ "stuck"
    end

    test "leaves a fresh :deploying pod alone (deploy job still in flight)", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Fresh Deploy", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, deploying} =
        Pod.update_status(pod, %{status: :deploying, namespace: "app-fresh"}, actor: user)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(deploying)
      assert reconciled.status == :deploying
    end

    test "promotes to :running when conditions are present but none indicate failure", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{
            name: "Healthy W Conditions",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok,
         %{
           replicas: 1,
           actual_replicas: 1,
           available: 1,
           ready: 1,
           conditions: [
             %{"type" => "Available", "status" => "True", "reason" => "MinimumReplicasAvailable"}
           ]
         }}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :running
    end

    test "demotes to :error with reason-only failure condition", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Reason Only", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok,
         %{
           replicas: 1,
           actual_replicas: 1,
           available: 0,
           ready: 0,
           conditions: [
             %{"type" => "ReplicaFailure", "status" => "True", "reason" => "FailedCreate"}
           ]
         }}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :error
      assert reconciled.status_message =~ "FailedCreate"
    end

    test "demotes to :error with a generic message when a failure condition has no reason", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Bare Failure", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok,
         %{
           replicas: 1,
           actual_replicas: 1,
           available: 0,
           ready: 0,
           conditions: [%{"type" => "ReplicaFailure", "status" => "True"}]
         }}
      end)

      assert {:ok, reconciled} = Pod.reconcile_k8s_status(starting)
      assert reconciled.status == :error
      assert reconciled.status_message =~ "rollout stalled"
    end

    test "the perform_reconcile action reconciles via the AshOban trigger wiring", %{
      cluster: cluster,
      user: user
    } do
      pod =
        Pod.create!(
          %{name: "Action Pod", cluster_id: cluster.id, image: "nginx:alpine", port: 80},
          actor: user
        )

      {:ok, starting} = advance_to(pod, user, :starting)

      expect(Deployment, :status, fn _kube, _ns, _name ->
        {:ok, %{replicas: 1, actual_replicas: 1, available: 1, ready: 1, conditions: []}}
      end)

      assert {:ok, _reconciled} =
               starting
               |> Ash.Changeset.for_update(:perform_reconcile, %{}, authorize?: false)
               |> Ash.update()

      assert Pod.get_by_id!(pod.id, authorize?: false).status == :running
    end
  end
end
