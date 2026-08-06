defmodule FluxVale.Clients.K8s.Resources.Deployment do
  @moduledoc """
  CRUD operations for Kubernetes Deployments.

  Deployments manage the lifecycle of customer application pods, providing:
  - Rolling updates and rollbacks
  - Scaling replica count
  - Self-healing (restarting failed pods)

  ## Simplified Spec Format

  Callers pass a simplified FluxVale spec:

      %{
        image: "nginx:alpine",           # Required: container image
        port: 80,                        # Required: container port
        cpu: 0.5,                        # Optional: CPU cores (default: 0.5)
        memory: 256,                     # Optional: Memory in MB (default: 256)
        env: %{"KEY" => "value"},        # Optional: environment variables
        replicas: 1,                     # Optional: replica count (default: 1)
        storage_mount: "/data"          # Optional: PVC mount path
      }

  ## Resource Limits

  Resource limits are automatically calculated as 2x the request values:
  - CPU limit: `cpu * 2` cores
  - Memory limit: `memory * 2` MB

  This provides headroom for bursts while keeping costs predictable.

  The module internally builds the full K8s Deployment manifest.
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  # Strips server-managed fields from a Kubernetes resource before apply operations.
  # Kubernetes rejects managedFields in apply operations - they must be removed.
  # This helper ensures the resource can be successfully applied.
  @spec strip_managed_fields(map()) :: map()
  defp strip_managed_fields(resource) when is_map(resource) do
    Map.update(resource, "metadata", %{}, fn meta -> Map.delete(meta, "managedFields") end)
  end

  @typedoc "Simplified deployment specification"
  @type spec :: %{
          required(:image) => String.t(),
          required(:port) => integer(),
          optional(:cpu) => float(),
          optional(:memory) => integer(),
          optional(:env) => map(),
          optional(:replicas) => integer(),
          optional(:storage_mount) => String.t(),
          optional(:pvc_name) => String.t(),
          optional(:sftp_enabled) => boolean()
        }

  @default_cpu 0.5
  @default_memory 256
  @default_replicas 1
  @sftpgo_image Application.compile_env(
                  :flux_vale,
                  :sftpgo_image,
                  "ghcr.io/drakkan/sftpgo:v2.7.4-alpine"
                )

  @sftp_admin_secret "sftpgo-sidecar-admin"

  @doc """
  Creates a Deployment from a simplified FluxVale spec.

  Returns `{:ok, deployment}` on success, `{:error, %Error{}}` on failure.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, spec) do
    req = create_req(kubeconfig)
    manifest = build_manifest(namespace, name, spec)

    case Kubereq.apply(req, manifest, "fluxvale") do
      {:ok, %{status: 201, body: body}} ->
        # Log create at info level (operationally significant)
        Logger.info("Created deployment: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        # Log update at debug level (SSA idempotent update, less significant)
        Logger.debug("Updated deployment: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets a deployment by namespace and name.
  """
  @spec get(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: {:ok, map()} | {:error, Error.t()}
  def get(kubeconfig, namespace, name) do
    req = create_req(kubeconfig)

    case Kubereq.get(req, namespace, name) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Upserts a deployment with a new spec.

  Creates the deployment if it doesn't exist, updates it if it does.
  This is a Server-Side Apply operation.
  """
  @spec upsert(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def upsert(kubeconfig, namespace, name, spec) do
    # Use apply with the full manifest to upsert
    create(kubeconfig, namespace, name, spec)
  end

  @doc """
  Deletes a deployment.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig)

    case Kubereq.delete(req, namespace, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted deployment: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("Deployment deletion initiated: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 404}} ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets the deployment status including replica counts.

  Returns `{:ok, %{replicas: int, available: int, ready: int, conditions: list}}`.
  """
  @spec status(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def status(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, deployment} ->
        spec_replicas = get_in(deployment, ["spec", "replicas"]) || 0
        status_replicas = get_in(deployment, ["status", "replicas"]) || 0
        available = get_in(deployment, ["status", "availableReplicas"]) || 0
        ready = get_in(deployment, ["status", "readyReplicas"]) || 0
        conditions = get_in(deployment, ["status", "conditions"]) || []

        {:ok,
         %{
           replicas: spec_replicas,
           actual_replicas: status_replicas,
           available: available,
           ready: ready,
           conditions: conditions
         }}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Scales a deployment to the specified replica count.
  """
  @spec scale(Kubereq.Kubeconfig.t(), String.t(), String.t(), integer()) ::
          {:ok, map()} | {:error, Error.t()}
  def scale(kubeconfig, namespace, name, replicas) when is_integer(replicas) and replicas >= 0 do
    # Get current deployment and update just the replica count
    case get(kubeconfig, namespace, name) do
      {:ok, deployment} ->
        # Modify the spec directly
        # Must strip managedFields before applying - Kubernetes rejects them in apply operations
        updated =
          deployment
          |> strip_managed_fields()
          |> put_in(["spec", "replicas"], replicas)

        req = create_req(kubeconfig)

        case Kubereq.apply(req, updated, "fluxvale") do
          {:ok, %{status: 200, body: body}} ->
            Logger.debug("Scaled deployment #{namespace}/#{name} to #{replicas} replicas")
            {:ok, body}

          {:ok, %{status: status, body: body}} ->
            {:error, Error.from_response({:ok, %{status: status, body: body}})}

          {:error, error} ->
            {:error, Error.from_response({:error, error})}
        end

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Performs a rolling restart by updating the pod template annotation.
  """
  @spec restart(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def restart(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, deployment} ->
        # Add/update a restart annotation with current timestamp
        restart_at = DateTime.to_iso8601(DateTime.utc_now())

        # Must strip managedFields before applying - Kubernetes rejects them in apply operations
        updated =
          deployment
          |> strip_managed_fields()
          |> update_in(["spec", "template", "metadata", "annotations"], fn
            nil -> %{"fluxvale.io/restartedAt" => restart_at}
            ann -> Map.put(ann, "fluxvale.io/restartedAt", restart_at)
          end)

        req = create_req(kubeconfig)

        case Kubereq.apply(req, updated, "fluxvale") do
          {:ok, %{status: 200, body: body}} ->
            Logger.debug("Restarted deployment: #{namespace}/#{name}")
            {:ok, body}

          {:ok, %{status: status, body: body}} ->
            {:error, Error.from_response({:ok, %{status: status, body: body}})}

          {:error, error} ->
            {:error, Error.from_response({:error, error})}
        end

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Polls until the deployment has the desired number of ready replicas.

  This is retained as a K8s client utility used by the `k8s_integration` tests to
  synchronize on real-cluster readiness. The production pod-deploy path no longer
  calls it — the status reconciler (fluxvale-ozu.4) reflects readiness into
  `Pod.status` asynchronously instead of blocking the caller.

  Options:
  - `:timeout_ms` - Maximum time to wait (default: 60000)
  - `:poll_interval_ms` - Polling interval (default: 1000)
  """
  @spec wait_for_ready(Kubereq.Kubeconfig.t(), String.t(), String.t(), keyword()) ::
          :ok | {:error, Error.t()}
  def wait_for_ready(kubeconfig, namespace, name, opts \\ []) do
    timeout = Keyword.get(opts, :timeout_ms, 60_000)
    interval = Keyword.get(opts, :poll_interval_ms, 1_000)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_ready(kubeconfig, namespace, name, deadline, interval)
  end

  # Note: Process.sleep is used here for polling the Kubernetes API.
  # This is a legitimate use case - we're waiting for an external resource
  # (K8s deployment) to reach a desired state, not waiting for an Elixir
  # process. Process.monitor/1 doesn't apply here as there's no process to
  # monitor - we must poll the API to check deployment status.
  defp do_wait_for_ready(kubeconfig, namespace, name, deadline, interval) do
    case status(kubeconfig, namespace, name) do
      {:ok, %{replicas: desired, ready: ready}} when ready >= desired and desired > 0 ->
        :ok

      {:ok, %{replicas: 0}} ->
        :ok

      {:ok, status} ->
        now = System.monotonic_time(:millisecond)

        if now >= deadline do
          {:error,
           Error.timeout(
             "Timeout waiting for deployment #{namespace}/#{name} to be ready. " <>
               "Status: #{inspect(status)}"
           )}
        else
          Process.sleep(interval)
          do_wait_for_ready(kubeconfig, namespace, name, deadline, interval)
        end

      {:error, error} ->
        {:error, error}
    end
  end

  # Private helpers

  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "apps/v1",
      kind: "Deployment"
    )
  end

  defp build_manifest(namespace, name, spec) do
    cpu = Map.get(spec, :cpu, @default_cpu)
    memory = Map.get(spec, :memory, @default_memory)
    replicas = Map.get(spec, :replicas, @default_replicas)
    image = spec.image
    port = spec.port
    env = Map.get(spec, :env, %{})

    # Build environment variables
    env_vars =
      Enum.map(env, fn {key, value} ->
        %{"name" => key, "value" => to_string(value)}
      end)

    # Build container spec
    container = %{
      "name" => "app",
      "image" => image,
      "ports" => [%{"containerPort" => port}],
      "resources" => %{
        "requests" => %{
          "cpu" => to_string(cpu),
          "memory" => "#{memory}Mi"
        },
        "limits" => %{
          "cpu" => to_string(cpu * 2),
          "memory" => "#{memory * 2}Mi"
        }
      },
      "env" => env_vars,
      "readinessProbe" => build_readiness_probe(port),
      "startupProbe" => build_startup_probe(port)
    }

    # Add volume mount if storage is configured
    storage_mount = Map.get(spec, :storage_mount)
    pvc_name = Map.get(spec, :pvc_name)
    sftp_enabled = Map.get(spec, :sftp_enabled, false)

    mount = if storage_mount && pvc_name, do: %{"name" => "storage", "mountPath" => storage_mount}

    app_container =
      if mount do
        Map.put(container, "volumeMounts", [mount])
      else
        container
      end

    sftpgo_sidecar = if sftp_enabled, do: build_sftpgo_sidecar(mount)

    containers =
      if sftpgo_sidecar do
        [app_container, sftpgo_sidecar]
      else
        [app_container]
      end

    # Build volumes if storage is configured
    volumes =
      if storage_mount && pvc_name do
        [
          %{
            "name" => "storage",
            "persistentVolumeClaim" => %{"claimName" => pvc_name}
          }
        ]
      else
        []
      end

    pod_spec =
      if volumes == [] do
        %{"containers" => containers}
      else
        %{
          "containers" => containers,
          "volumes" => volumes
        }
      end

    %{
      "apiVersion" => "apps/v1",
      "kind" => "Deployment",
      "metadata" => %{
        "name" => name,
        "namespace" => namespace,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "spec" => %{
        "replicas" => replicas,
        "selector" => %{
          "matchLabels" => %{"app.kubernetes.io/name" => name}
        },
        "template" => %{
          "metadata" => %{
            "labels" => %{
              "app.kubernetes.io/managed-by" => "fluxvale",
              "app.kubernetes.io/name" => name
            }
          },
          "spec" => pod_spec
        }
      }
    }
  end

  @doc false
  @spec build_readiness_probe(integer()) :: map()
  def build_readiness_probe(port) do
    %{
      "httpGet" => %{"path" => "/", "port" => port},
      "periodSeconds" => 5,
      "failureThreshold" => 3
    }
  end

  @doc false
  @spec build_startup_probe(integer()) :: map()
  def build_startup_probe(port) do
    %{
      "httpGet" => %{"path" => "/", "port" => port},
      "periodSeconds" => 5,
      "failureThreshold" => 18
    }
  end

  defp build_sftpgo_sidecar(nil), do: nil

  defp build_sftpgo_sidecar(mount) do
    %{
      "name" => "sftpgo",
      "image" => @sftpgo_image,
      "ports" => [
        %{"containerPort" => 2022, "name" => "sftp"},
        %{"containerPort" => 8080, "name" => "http"}
      ],
      "resources" => %{
        "requests" => %{"cpu" => "50m", "memory" => "64Mi"},
        "limits" => %{"cpu" => "200m", "memory" => "256Mi"}
      },
      "env" => build_sftpgo_admin_env(),
      "volumeMounts" => [mount]
    }
  end

  defp build_sftpgo_admin_env do
    [
      %{"name" => "SFTPGO_DATA_PROVIDER__CREATE_DEFAULT_ADMIN", "value" => "true"},
      %{"name" => "SFTPGO_DEFAULT_ADMIN_USERNAME", "value" => "admin"},
      %{
        "name" => "SFTPGO_DEFAULT_ADMIN_PASSWORD",
        "valueFrom" => %{
          "secretKeyRef" => %{
            "name" => @sftp_admin_secret,
            "key" => "SFTPGO_DEFAULT_ADMIN_PASSWORD"
          }
        }
      }
    ]
  end
end
