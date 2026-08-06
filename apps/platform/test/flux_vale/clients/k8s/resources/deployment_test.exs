defmodule FluxVale.Clients.K8s.Resources.DeploymentTest do
  use FluxVale.Clients.K8sCase, async: true
  use Mimic

  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Deployment

  setup do
    stub(Kubereq, :attach, fn req, _opts -> req end)
    {:ok, kubeconfig: %{}, namespace: "test-ns"}
  end

  describe "create/4" do
    test "creates deployment with minimal spec", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["apiVersion"] == "apps/v1"
        assert manifest["kind"] == "Deployment"
        assert manifest["metadata"]["name"] == "my-app"
        assert manifest["spec"]["replicas"] == 1
        assert length(manifest["spec"]["template"]["spec"]["containers"]) == 1

        container = hd(manifest["spec"]["template"]["spec"]["containers"])
        assert container["image"] == "nginx:alpine"
        assert container["ports"] == [%{"containerPort" => 80}]

        # Check default resources
        assert container["resources"]["requests"]["cpu"] == "0.5"
        assert container["resources"]["requests"]["memory"] == "256Mi"
        assert container["resources"]["limits"]["cpu"] == "1.0"
        assert container["resources"]["limits"]["memory"] == "512Mi"

        # Check health probes
        assert container["readinessProbe"]["httpGet"]["port"] == 80
        assert container["readinessProbe"]["httpGet"]["path"] == "/"
        assert container["readinessProbe"]["periodSeconds"] == 5
        assert container["readinessProbe"]["failureThreshold"] == 3

        assert container["startupProbe"]["httpGet"]["port"] == 80
        assert container["startupProbe"]["httpGet"]["path"] == "/"
        assert container["startupProbe"]["periodSeconds"] == 5
        assert container["startupProbe"]["failureThreshold"] == 18

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 80}
      assert {:ok, deployment} = Deployment.create(kubeconfig, ns, "my-app", spec)
      assert deployment["metadata"]["name"] == "my-app"
    end

    test "creates deployment with full spec including env and storage", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        container = hd(manifest["spec"]["template"]["spec"]["containers"])

        # Check custom resources
        assert container["resources"]["requests"]["cpu"] == "1.0"
        assert container["resources"]["requests"]["memory"] == "512Mi"

        # Check environment variables
        env = container["env"]
        assert Enum.any?(env, &(&1["name"] == "DATABASE_URL" && &1["value"] == "postgres://db"))

        # Check volume mounts
        assert container["volumeMounts"] == [%{"name" => "storage", "mountPath" => "/data"}]

        # Check volumes
        volumes = manifest["spec"]["template"]["spec"]["volumes"]

        assert Enum.any?(
                 volumes,
                 &(&1["name"] == "storage" && &1["persistentVolumeClaim"]["claimName"] == "my-pvc")
               )

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        image: "redis:alpine",
        port: 6379,
        cpu: 1.0,
        memory: 512,
        replicas: 3,
        env: %{"DATABASE_URL" => "postgres://db"},
        storage_mount: "/data",
        pvc_name: "my-pvc"
      }

      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "redis-app", spec)
    end

    test "returns updated deployment when already exists (200)", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 200, body: %{"metadata" => %{"name" => "existing-app"}}}}
      end)

      spec = %{image: "nginx:alpine", port: 80}
      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "existing-app", spec)
    end

    test "returns error on API failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:ok, %{status: 403, body: %{"message" => "Forbidden"}}}
      end)

      spec = %{image: "nginx:alpine", port: 80}

      assert {:error, %Error{reason: :forbidden}} =
               Deployment.create(kubeconfig, ns, "forbidden-app", spec)
    end

    test "returns error on connection failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, _manifest, _fm ->
        {:error, %{reason: :econnrefused}}
      end)

      spec = %{image: "nginx:alpine", port: 80}

      assert {:error, %Error{reason: :connection_error}} =
               Deployment.create(kubeconfig, ns, "error-app", spec)
    end
  end

  describe "create/4 with SFTP sidecar" do
    test "injects sftpgo sidecar when sftp_enabled with storage", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        containers = manifest["spec"]["template"]["spec"]["containers"]
        assert length(containers) == 2

        [app, sftpgo] = containers
        assert app["name"] == "app"
        assert sftpgo["name"] == "sftpgo"
        assert sftpgo["image"] == "ghcr.io/drakkan/sftpgo:v2.7.4-alpine"

        sftp_ports = Enum.map(sftpgo["ports"], & &1["containerPort"])
        assert 2022 in sftp_ports
        assert 8080 in sftp_ports

        assert sftpgo["resources"]["requests"]["memory"] == "64Mi"
        assert sftpgo["resources"]["limits"]["memory"] == "256Mi"

        assert sftpgo["volumeMounts"] == [%{"name" => "storage", "mountPath" => "/data"}]
        assert app["volumeMounts"] == [%{"name" => "storage", "mountPath" => "/data"}]

        env_names = Enum.map(sftpgo["env"], & &1["name"])

        assert "SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN" in env_names
        assert "SFTPGO_DEFAULT_ADMIN_USERNAME" in env_names
        assert "SFTPGO_DEFAULT_ADMIN_PASSWORD" in env_names

        create_admin =
          Enum.find(sftpgo["env"], &(&1["name"] == "SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN"))

        assert create_admin["value"] == "true"

        password_env = Enum.find(sftpgo["env"], &(&1["name"] == "SFTPGO_DEFAULT_ADMIN_PASSWORD"))
        assert password_env["valueFrom"]["secretKeyRef"]["name"] == "sftpgo-sidecar-admin"
        assert password_env["valueFrom"]["secretKeyRef"]["key"] == "SFTPGO_DEFAULT_ADMIN_PASSWORD"

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        image: "nginx:alpine",
        port: 80,
        storage_mount: "/data",
        pvc_name: "app-data",
        sftp_enabled: true
      }

      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "sftp-app", spec)
    end

    test "does not inject sidecar when sftp_enabled is false", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        containers = manifest["spec"]["template"]["spec"]["containers"]
        assert length(containers) == 1
        assert hd(containers)["name"] == "app"
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        image: "nginx:alpine",
        port: 80,
        storage_mount: "/data",
        pvc_name: "app-data",
        sftp_enabled: false
      }

      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "no-sftp-app", spec)
    end

    test "does not inject sidecar when sftp_enabled but no storage", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        containers = manifest["spec"]["template"]["spec"]["containers"]
        assert length(containers) == 1
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 80, sftp_enabled: true}

      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "no-storage-app", spec)
    end

    test "defaults to single container when sftp_enabled not specified", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        containers = manifest["spec"]["template"]["spec"]["containers"]
        assert length(containers) == 1
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 80, storage_mount: "/data", pvc_name: "app-data"}

      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "default-app", spec)
    end
  end

  describe "create/4 health probes" do
    test "readinessProbe uses the configured port", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        container = hd(manifest["spec"]["template"]["spec"]["containers"])
        probe = container["readinessProbe"]

        assert probe["httpGet"]["port"] == 8080
        assert probe["httpGet"]["path"] == "/"
        assert probe["periodSeconds"] == 5
        assert probe["failureThreshold"] == 3
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 8080}
      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "probe-app", spec)
    end

    test "startupProbe has generous failureThreshold for slow starts", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        container = hd(manifest["spec"]["template"]["spec"]["containers"])
        probe = container["startupProbe"]

        assert probe["httpGet"]["port"] == 3000
        assert probe["periodSeconds"] == 5
        assert probe["failureThreshold"] == 18
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "node:alpine", port: 3000}
      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "slow-start-app", spec)
    end

    test "no livenessProbe on app container", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        container = hd(manifest["spec"]["template"]["spec"]["containers"])
        refute Map.has_key?(container, "livenessProbe")
        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 80}
      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "no-liveness-app", spec)
    end

    test "probes only on app container, not SFTPGo sidecar", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        [app, sftpgo] = manifest["spec"]["template"]["spec"]["containers"]

        assert Map.has_key?(app, "readinessProbe")
        assert Map.has_key?(app, "startupProbe")
        refute Map.has_key?(sftpgo, "readinessProbe")
        refute Map.has_key?(sftpgo, "startupProbe")

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{
        image: "nginx:alpine",
        port: 80,
        storage_mount: "/data",
        pvc_name: "app-data",
        sftp_enabled: true
      }

      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "sftp-probe-app", spec)
    end
  end

  describe "get/3" do
    test "returns deployment on success", %{kubeconfig: kubeconfig, namespace: ns} do
      deployment = %{
        "metadata" => %{"name" => "my-app", "namespace" => ns},
        "spec" => %{"replicas" => 2},
        "status" => %{"availableReplicas" => 2}
      }

      expect(Kubereq, :get, fn _req, _ns, "my-app" ->
        {:ok, %{status: 200, body: deployment}}
      end)

      assert {:ok, got} = Deployment.get(kubeconfig, ns, "my-app")
      assert got["metadata"]["name"] == "my-app"
    end

    test "returns not_found error for 404", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-app" ->
        {:ok, %{status: 404, body: %{}}}
      end)

      assert {:error, %Error{reason: :not_found}} = Deployment.get(kubeconfig, ns, "missing-app")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "error-app" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Deployment.get(kubeconfig, ns, "error-app")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "unreachable-app" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Deployment.get(kubeconfig, ns, "unreachable-app")
    end
  end

  describe "upsert/4" do
    test "updates deployment with new spec", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["name"] == "my-app"
        {:ok, %{status: 200, body: manifest}}
      end)

      spec = %{image: "nginx:latest", port: 80}
      assert {:ok, _result} = Deployment.upsert(kubeconfig, ns, "my-app", spec)
    end
  end

  describe "delete/3" do
    test "deletes deployment successfully", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "my-app" ->
        {:ok, %{status: 200}}
      end)

      assert :ok = Deployment.delete(kubeconfig, ns, "my-app")
    end

    test "returns ok when deletion initiated (202)", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "terminating-app" ->
        {:ok, %{status: 202}}
      end)

      assert :ok = Deployment.delete(kubeconfig, ns, "terminating-app")
    end

    test "returns not_found error for missing deployment", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      expect(Kubereq, :delete, fn _req, _ns, "missing-app" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Deployment.delete(kubeconfig, ns, "missing-app")
    end

    test "returns api_error for server errors", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "error-app" ->
        {:ok, %{status: 500, body: %{"message" => "Internal server error"}}}
      end)

      assert {:error, %Error{reason: :api_error, status_code: 500}} =
               Deployment.delete(kubeconfig, ns, "error-app")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :delete, fn _req, _ns, "unreachable-app" ->
        {:error, %{reason: :timeout}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Deployment.delete(kubeconfig, ns, "unreachable-app")
    end
  end

  describe "status/3" do
    test "returns replica counts and conditions", %{kubeconfig: kubeconfig, namespace: ns} do
      deployment = %{
        "metadata" => %{"name" => "my-app"},
        "spec" => %{"replicas" => 3},
        "status" => %{
          "replicas" => 3,
          "availableReplicas" => 2,
          "readyReplicas" => 2,
          "conditions" => [%{"type" => "Available", "status" => "True"}]
        }
      }

      expect(Kubereq, :get, fn _req, _ns, "my-app" ->
        {:ok, %{status: 200, body: deployment}}
      end)

      assert {:ok, status} = Deployment.status(kubeconfig, ns, "my-app")
      assert status.replicas == 3
      assert status.actual_replicas == 3
      assert status.available == 2
      assert status.ready == 2
      assert length(status.conditions) == 1
    end

    test "handles missing status fields gracefully", %{kubeconfig: kubeconfig, namespace: ns} do
      deployment = %{
        "metadata" => %{"name" => "new-app"},
        "spec" => %{}
      }

      expect(Kubereq, :get, fn _req, _ns, "new-app" ->
        {:ok, %{status: 200, body: deployment}}
      end)

      assert {:ok, status} = Deployment.status(kubeconfig, ns, "new-app")
      assert status.replicas == 0
      assert status.available == 0
      assert status.ready == 0
    end

    test "returns error when deployment not found", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-app" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Deployment.status(kubeconfig, ns, "missing-app")
    end
  end

  describe "scale/4" do
    test "scales deployment to specified replicas", %{kubeconfig: kubeconfig, namespace: ns} do
      # First call is get
      expect(Kubereq, :get, fn _req, _ns, "scalable-app" ->
        {:ok,
         %{
           status: 200,
           body: %{"metadata" => %{"name" => "scalable-app"}, "spec" => %{"replicas" => 1}}
         }}
      end)

      # Second call is apply
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["spec"]["replicas"] == 5
        {:ok, %{status: 200, body: manifest}}
      end)

      assert {:ok, _result} = Deployment.scale(kubeconfig, ns, "scalable-app", 5)
    end

    test "returns error when deployment not found", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "missing-app" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Deployment.scale(kubeconfig, ns, "missing-app", 3)
    end

    test "returns connection_error on get failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "error-app" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Deployment.scale(kubeconfig, ns, "error-app", 3)
    end
  end

  describe "restart/3" do
    test "adds restart annotation to deployment", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "restart-app" ->
        {:ok,
         %{
           status: 200,
           body: %{
             "metadata" => %{"name" => "restart-app"},
             "spec" => %{
               "template" => %{"metadata" => %{"annotations" => %{"existing" => "value"}}}
             }
           }
         }}
      end)

      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        annotations = get_in(manifest, ["spec", "template", "metadata", "annotations"])
        assert annotations["existing"] == "value"
        assert is_binary(annotations["fluxvale.io/restartedAt"])

        {:ok, %{status: 200, body: manifest}}
      end)

      assert {:ok, _result} = Deployment.restart(kubeconfig, ns, "restart-app")
    end

    test "creates annotations map when none exists", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "no-ann-app" ->
        {:ok,
         %{
           status: 200,
           body: %{
             "metadata" => %{"name" => "no-ann-app"},
             "spec" => %{"template" => %{"metadata" => %{}}}
           }
         }}
      end)

      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        annotations = get_in(manifest, ["spec", "template", "metadata", "annotations"])
        assert is_binary(annotations["fluxvale.io/restartedAt"])

        {:ok, %{status: 200, body: manifest}}
      end)

      assert {:ok, _result} = Deployment.restart(kubeconfig, ns, "no-ann-app")
    end

    test "returns error when get fails", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "error-app" ->
        {:ok, %{status: 404}}
      end)

      assert {:error, %Error{reason: :not_found}} =
               Deployment.restart(kubeconfig, ns, "error-app")
    end

    test "returns connection_error on network failure", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :get, fn _req, _ns, "unreachable-app" ->
        {:error, %{reason: :econnrefused}}
      end)

      assert {:error, %Error{reason: :connection_error}} =
               Deployment.restart(kubeconfig, ns, "unreachable-app")
    end
  end

  describe "wait_for_ready/4" do
    test "returns ok when deployment is ready", %{kubeconfig: kubeconfig, namespace: ns} do
      deployment = %{
        "metadata" => %{"name" => "ready-app"},
        "spec" => %{"replicas" => 2},
        "status" => %{
          "replicas" => 2,
          "readyReplicas" => 2
        }
      }

      expect(Kubereq, :get, fn _req, _ns, "ready-app" ->
        {:ok, %{status: 200, body: deployment}}
      end)

      assert :ok = Deployment.wait_for_ready(kubeconfig, ns, "ready-app", poll_interval_ms: 10)
    end

    test "returns ok for zero replicas", %{kubeconfig: kubeconfig, namespace: ns} do
      deployment = %{
        "metadata" => %{"name" => "zero-app"},
        "spec" => %{"replicas" => 0},
        "status" => %{"replicas" => 0, "readyReplicas" => 0}
      }

      expect(Kubereq, :get, fn _req, _ns, "zero-app" ->
        {:ok, %{status: 200, body: deployment}}
      end)

      assert :ok = Deployment.wait_for_ready(kubeconfig, ns, "zero-app", poll_interval_ms: 10)
    end

    test "returns timeout when deployment doesn't become ready", %{
      kubeconfig: kubeconfig,
      namespace: ns
    } do
      deployment = %{
        "metadata" => %{"name" => "slow-app"},
        "spec" => %{"replicas" => 3},
        "status" => %{
          "replicas" => 3,
          "readyReplicas" => 1
        }
      }

      # Mock Kubereq.get (called by status/3)
      stub(Kubereq, :get, fn _req, _ns, "slow-app" ->
        {:ok, %{status: 200, body: deployment}}
      end)

      assert {:error, %Error{reason: :timeout}} =
               Deployment.wait_for_ready(kubeconfig, ns, "slow-app",
                 timeout_ms: 50,
                 poll_interval_ms: 10
               )
    end
  end

  describe "build_manifest/2 helper (via create/4)" do
    test "manifest has correct labels", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        assert manifest["metadata"]["labels"]["app.kubernetes.io/managed-by"] == "fluxvale"
        assert manifest["metadata"]["labels"]["app.kubernetes.io/name"] == "labeled-app"

        template_labels = manifest["spec"]["template"]["metadata"]["labels"]
        assert template_labels["app.kubernetes.io/managed-by"] == "fluxvale"
        assert template_labels["app.kubernetes.io/name"] == "labeled-app"

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 80}
      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "labeled-app", spec)
    end

    test "manifest has correct selector", %{kubeconfig: kubeconfig, namespace: ns} do
      expect(Kubereq, :apply, fn _req, manifest, _fm ->
        selector = manifest["spec"]["selector"]["matchLabels"]
        assert selector["app.kubernetes.io/name"] == "selected-app"

        template_labels = manifest["spec"]["template"]["metadata"]["labels"]
        assert template_labels["app.kubernetes.io/name"] == "selected-app"

        {:ok, %{status: 201, body: manifest}}
      end)

      spec = %{image: "nginx:alpine", port: 80}
      assert {:ok, _result} = Deployment.create(kubeconfig, ns, "selected-app", spec)
    end
  end
end
