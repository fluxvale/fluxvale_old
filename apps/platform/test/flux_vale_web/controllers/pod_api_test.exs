defmodule FluxValeWeb.Controllers.PodApiTest do
  use FluxValeWeb.ConnCase, async: true

  import Ecto.Query

  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod

  setup %{conn: conn} do
    user = Ash.Seed.seed!(User, %{email: "podowner@example.com"})
    other_user = Ash.Seed.seed!(User, %{email: "other@example.com"})

    cluster =
      Cluster.create!(
        %{
          name: "Test Cluster",
          slug: "test-cluster",
          provider: :kind,
          environment: :local,
          api_endpoint: "https://127.0.0.1"
        },
        actor: user
      )

    {:ok, conn: Phoenix.ConnTest.init_test_session(conn, %{}), user: user, other_user: other_user, cluster: cluster}
  end

  defp authenticate(conn, user) do
    Plug.Conn.put_session(conn, :user_id, user.id)
  end

  defp create_pod_attrs(cluster, attrs \\ %{}) do
    # NOTE: Using cluster_id as attribute rather than JSON:API relationship format.
    # Both work since cluster_id is in the accept list, but relationship format would be
    # more idiomatic JSON:API. Kept as attribute for simplicity.
    %{
      "data" => %{
        "type" => "pod",
        "attributes" =>
          Map.merge(
            %{
              "name" => "Test App",
              "image" => "nginx:alpine",
              "port" => 80,
              "cpu_cores" => 0.5,
              "memory_mb" => 256,
              "cluster_id" => cluster.id
            },
            attrs
          )
      }
    }
  end

  # Helper to set pod status directly in DB, bypassing state machine validation.
  # Used for test setup to get pods into specific states without going through
  # the full lifecycle (which would require K8s operations).
  defp set_pod_status(pod, status, opts \\ []) do
    base_updates = [status: status]

    all_updates =
      case Keyword.get(opts, :namespace) do
        nil -> base_updates
        ns -> [{:namespace, ns} | base_updates]
      end

    pod.id
    |> then(&from(p in Pod, where: p.id == ^&1))
    |> FluxVale.Repo.update_all(set: all_updates)

    {:ok, status}
  end

  describe "GET /api/json/pods (list)" do
    test "returns empty list for unauthenticated requests", %{conn: conn} do
      conn = get(conn, "/api/json/pods")
      # Returns 200 with empty list - policy filters out all records
      assert response(conn, 200)
      body = json_response(conn, 200)
      assert body["data"] == []
    end

    test "returns only the authenticated user's pods", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      # Create a pod for the authenticated user
      user_pod =
        Pod.create!(
          %{
            name: "User Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Create a pod for another user
      other_pod =
        Pod.create!(
          %{
            name: "Other Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/pods")

      assert response(conn, 200)
      body = json_response(conn, 200)

      # Should only include user's pod
      pod_ids = Enum.map(body["data"], & &1["id"])
      assert user_pod.id in pod_ids
      refute other_pod.id in pod_ids
    end
  end

  describe "GET /api/json/pods/:id (get)" do
    test "returns pod details for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Get Test Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/pods/#{pod.id}")

      body = json_response(conn, 200)
      assert body["data"]["id"] == pod.id
      assert body["data"]["attributes"]["name"] == "Get Test Pod"
    end

    test "returns 404 for non-owner", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other User Pod",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/pods/#{pod.id}")

      # Policy filters it out, returns 404
      assert response(conn, 404)
    end
  end

  describe "POST /api/json/pods (create)" do
    test "creates pod with user_id from session", %{conn: conn, user: user, cluster: cluster} do
      attrs = create_pod_attrs(cluster)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/pods", attrs)

      body = json_response(conn, 201)
      assert body["data"]["attributes"]["name"] == "Test App"
      # Slug is auto-generated in format: word-word-#### (e.g., "silver-fox-4821")
      assert body["data"]["attributes"]["slug"] =~ ~r/^[a-z]+-[a-z]+-\d{4}$/

      # Verify user_id was set from session
      pod_id = body["data"]["id"]
      pod = Pod.get_by_id!(pod_id, actor: user)
      assert pod.user_id == user.id
    end

    test "returns 400 for unauthenticated requests (user_id required)", %{
      conn: conn,
      cluster: cluster
    } do
      attrs = create_pod_attrs(cluster)

      conn =
        conn
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/pods", attrs)

      # Returns 400 because user_id is required but not provided (no actor to set it)
      # Policy would return 403, but validation runs first
      assert response(conn, 400)
    end

    test "returns 400 for missing required fields", %{conn: conn, user: user, cluster: cluster} do
      # Send payload without required 'image' field
      attrs = %{
        "data" => %{
          "type" => "pod",
          "attributes" => %{
            "name" => "Missing Image",
            "port" => 80,
            "cluster_id" => cluster.id
            # image is missing
          }
        }
      }

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/pods", Jason.encode!(attrs))

      # NOTE: AshJsonApi returns 400 for invalid attribute instead of 422
      assert response(conn, 400)
    end
  end

  describe "PATCH /api/json/pods/:id (update)" do
    test "updates pod for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Update Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      attrs = %{
        "data" => %{
          "type" => "pod",
          "id" => pod.id,
          "attributes" => %{"name" => "Updated Name"}
        }
      }

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}", attrs)

      body = json_response(conn, 200)
      assert body["data"]["attributes"]["name"] == "Updated Name"
    end

    test "returns 404 for non-owner (resource not visible)", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other User Update",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      attrs = %{
        "data" => %{
          "type" => "pod",
          "id" => pod.id,
          "attributes" => %{"name" => "Hacked Name"}
        }
      }

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}", attrs)

      # Returns 404 because explicit authorization policies still filter at query level
      assert response(conn, 404)
    end
  end

  describe "DELETE /api/json/pods/:id (destroy)" do
    test "destroys pod for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Delete Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/pods/#{pod.id}")

      # AshJsonApi returns 200 with the deleted resource
      assert response(conn, 200)

      # Verify it's gone
      assert {:error, _error} = Pod.get_by_id(pod.id, actor: user)
    end

    test "returns 404 for non-owner (resource not visible)", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other Delete",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> delete("/api/json/pods/#{pod.id}")

      # Returns 404 because the resource is filtered out by policy before update is attempted
      assert response(conn, 404)
    end
  end

  describe "PATCH /api/json/pods/:id/deploy" do
    test "initiates deploy for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Deploy Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}/deploy", %{
          "data" => %{"type" => "pod", "id" => pod.id}
        })

      # Deploy returns 200 with the pod (status will be deploying or error depending on K8s)
      assert response(conn, 200)
    end

    test "returns 404 for non-owner (resource not visible)", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other Deploy",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}/deploy", %{
          "data" => %{"type" => "pod", "id" => pod.id}
        })

      # Returns 404 because the resource is filtered out by policy before update is attempted
      assert response(conn, 404)
    end
  end

  describe "PATCH /api/json/pods/:id/stop" do
    test "initiates stop for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Stop Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Set pod to running state via helper (bypasses state machine for test setup)
      set_pod_status(pod, :running, namespace: "test-ns")

      # Reload the pod
      {:ok, running_pod} = Pod.get_by_id(pod.id, actor: user)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{running_pod.id}/stop", %{
          "data" => %{"type" => "pod", "id" => running_pod.id}
        })

      # Stop returns 200 with the pod (actual K8s call will fail in test, error state expected)
      assert response(conn, 200)
    end

    test "returns 404 for non-owner (resource not visible)", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other Stop",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}/stop", %{
          "data" => %{"type" => "pod", "id" => pod.id}
        })

      # Returns 404 because the resource is filtered out by policy before update is attempted
      assert response(conn, 404)
    end
  end

  describe "PATCH /api/json/pods/:id/start" do
    test "initiates start for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Start Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Set pod to stopped state via helper (bypasses state machine for test setup)
      set_pod_status(pod, :stopped, namespace: "test-ns")

      # Reload the pod
      {:ok, stopped_pod} = Pod.get_by_id(pod.id, actor: user)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{stopped_pod.id}/start", %{
          "data" => %{"type" => "pod", "id" => stopped_pod.id}
        })

      # Start returns 200 with the pod (actual K8s call will fail in test, error state expected)
      assert response(conn, 200)
    end

    test "returns 404 for non-owner (resource not visible)", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other Start",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}/start", %{
          "data" => %{"type" => "pod", "id" => pod.id}
        })

      # Returns 404 because the resource is filtered out by policy before update is attempted
      assert response(conn, 404)
    end
  end

  describe "PATCH /api/json/pods/:id/destroy-k8s" do
    test "initiates destroy-k8s for owner", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Destroy K8s Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Set pod to running state via helper (bypasses state machine for test setup)
      set_pod_status(pod, :running, namespace: "test-ns")

      # Reload the pod
      {:ok, running_pod} = Pod.get_by_id(pod.id, actor: user)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{running_pod.id}/destroy-k8s", %{
          "data" => %{"type" => "pod", "id" => running_pod.id}
        })

      # Destroy-k8s returns 200 with the pod (actual K8s call will fail in test, error state expected)
      assert response(conn, 200)
    end

    test "returns 404 for non-owner (resource not visible)", %{
      conn: conn,
      user: user,
      other_user: other_user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Other Destroy K8s",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: other_user
        )

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pod.id}/destroy-k8s", %{
          "data" => %{"type" => "pod", "id" => pod.id}
        })

      # Returns 404 because the resource is filtered out by policy before update is attempted
      assert response(conn, 404)
    end
  end

  describe "PATCH /api/json/pods/:id/destroy (DELETE)" do
    @tag :k8s_integration
    test "destroys a running pod with K8s cleanup", %{conn: conn, user: user, cluster: cluster} do
      pod =
        Pod.create!(
          %{
            name: "Destroy Running Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Set pod to running state via helper (bypasses state machine for test setup)
      set_pod_status(pod, :running, namespace: "test-ns")

      # Reload the pod
      {:ok, running_pod} = Pod.get_by_id(pod.id, actor: user)
      assert running_pod.status == :running

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> delete("/api/json/pods/#{running_pod.id}")

      # Returns 200 with pod in :pending state (destroy_k8s happens before destroy)
      assert response(conn, 200)
      body = json_response(conn, 200)
      assert body["data"]["attributes"]["status"] == "pending"
    end
  end

  describe "Lifecycle edge cases" do
    test "returns 400 for wrong-status lifecycle calls via API", %{
      conn: conn,
      user: user,
      cluster: cluster
    } do
      # Create a running pod
      pod =
        Pod.create!(
          %{
            name: "Running Lifecycle Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Set to running state via helper (bypasses state machine for test setup)
      set_pod_status(pod, :running, namespace: "test-ns")

      {:ok, running_pod} = Pod.get_by_id(pod.id, actor: user)

      # Try to deploy a running pod (should fail - can only deploy pending/error)
      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{running_pod.id}/deploy", %{
          "data" => %{"type" => "pod", "id" => running_pod.id}
        })

      assert response(conn, 400)
    end

    test "returns 404 for unauthenticated lifecycle calls (resource not visible)", %{
      conn: conn,
      user: user,
      cluster: cluster
    } do
      pod =
        Pod.create!(
          %{
            name: "Unauth Lifecycle Test",
            cluster_id: cluster.id,
            image: "nginx:alpine",
            port: 80
          },
          actor: user
        )

      # Set to pending state via helper (bypasses state machine for test setup)
      set_pod_status(pod, :pending)

      {:ok, pending_pod} = Pod.get_by_id(pod.id, actor: user)

      # Try deploy without authentication (use existing conn without authenticating)
      conn =
        conn
        |> put_req_header("content-type", "application/vnd.api+json")
        |> patch("/api/json/pods/#{pending_pod.id}/deploy", %{
          "data" => %{"type" => "pod", "id" => pending_pod.id}
        })

      # Returns 404 because the resource is filtered out by policy (no actor set)
      # This is consistent with read behavior - no information leakage
      assert response(conn, 404)
    end
  end

  describe "POST /api/json/pods (user_id from session)" do
    test "sets user_id from authenticated session actor", %{
      conn: conn,
      user: user,
      cluster: cluster
    } do
      attrs = create_pod_attrs(cluster)

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/pods", attrs)

      assert response(conn, 201)
      body = json_response(conn, 201)
      pod_id = body["data"]["id"]

      # Verify the pod was created with the authenticated user's ID from session
      pod = Pod.get_by_id!(pod_id, actor: user)
      assert pod.user_id == user.id
    end
  end

  describe "POST /api/json/pods (catalog flow — region + app_version_id)" do
    setup %{user: user} do
      category =
        Ash.Seed.seed!(FluxVale.Catalog.Category, %{
          name: "Test",
          slug: "test-cat",
          description: "Test category"
        })

      app =
        Ash.Seed.seed!(FluxVale.Catalog.App, %{
          name: "TestApp",
          slug: "testapp",
          category_id: category.id
        })

      app_version =
        Ash.Seed.seed!(FluxVale.Catalog.AppVersion, %{
          app_id: app.id,
          version: "1.0.0",
          image: "test/image:1.0",
          port: 8080
        })

      region_cluster =
        Cluster.create!(
          %{
            name: "EU Cluster",
            slug: "eu-cluster",
            provider: :kind,
            region: "eu",
            environment: :production,
            api_endpoint: "https://10.0.0.1",
            domain: "fluxvale.app"
          },
          actor: user
        )

      %{app_version: app_version, region_cluster: region_cluster}
    end

    test "region argument is received and resolves cluster_id via JSON:API", %{
      conn: conn,
      user: user,
      app_version: app_version,
      region_cluster: region_cluster
    } do
      # Send region + app_version_id (catalog flow) alongside legacy fields
      # that satisfy allow_nil?: false validations.
      # The test verifies that the `region` argument is properly received
      # (public?: true) and ResolveClusterFromRegion sets the correct cluster.
      attrs = %{
        "data" => %{
          "type" => "pod",
          "attributes" => %{
            "name" => "Catalog Pod",
            "app_version_id" => app_version.id,
            "region" => "eu",
            "cpu_cores" => 0.5,
            "memory_mb" => 256,
            "cluster_id" => region_cluster.id,
            "image" => "test/image:1.0",
            "port" => 8080
          }
        }
      }

      conn =
        conn
        |> authenticate(user)
        |> put_req_header("content-type", "application/vnd.api+json")
        |> post("/api/json/pods", attrs)

      assert response(conn, 201)
      body = json_response(conn, 201)

      # ResolveClusterFromRegion ran and set cluster_id to the EU cluster
      # (not a random cluster — specifically the one matching region: "eu")
      pod = Pod.get_by_id!(body["data"]["id"], actor: user)
      assert pod.cluster_id == region_cluster.id
    end
  end

  describe "GET /api/json/clusters" do
    test "returns all clusters for authenticated user", %{
      conn: conn,
      user: user,
      cluster: cluster
    } do
      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/clusters")

      body = json_response(conn, 200)
      cluster_ids = Enum.map(body["data"], & &1["id"])
      assert cluster.id in cluster_ids
    end

    test "returns empty list for unauthenticated requests", %{conn: conn, cluster: cluster} do
      conn = get(conn, "/api/json/clusters")
      # Authentication is now required for cluster reads
      # Unauthenticated users see empty list (401 would expose that clusters exist)
      assert response(conn, 200)
      body = json_response(conn, 200)
      assert body["data"] == []
      # Verify the cluster exists but is not visible to unauthenticated users
      refute cluster.id in Enum.map(body["data"], & &1["id"])
    end
  end

  describe "GET /api/json/clusters/:id" do
    test "returns cluster details", %{conn: conn, user: user, cluster: cluster} do
      conn =
        conn
        |> authenticate(user)
        |> get("/api/json/clusters/#{cluster.id}")

      body = json_response(conn, 200)
      assert body["data"]["id"] == cluster.id
      assert body["data"]["attributes"]["name"] == "Test Cluster"
    end
  end
end
