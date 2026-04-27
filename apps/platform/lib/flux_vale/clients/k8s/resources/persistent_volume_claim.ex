defmodule FluxVale.Clients.K8s.Resources.PersistentVolumeClaim do
  @moduledoc """
  CRUD operations for Kubernetes PersistentVolumeClaims.

  PVCs provide persistent storage for customer app data. They use the
  default StorageClass provisioned in the cluster.

  ## Simplified Spec Format

      %{
        size: "1Gi",                  # Required: storage size (e.g., "1Gi", "500Mi")
        access_mode: "ReadWriteOnce"  # Optional: default is ReadWriteOnce
      }

  Supported access modes:
  - `"ReadWriteOnce"` - Mounted as read-write by a single node (default)
  - `"ReadOnlyMany"` - Mounted as read-only by many nodes
  - `"ReadWriteMany"` - Mounted as read-write by many nodes

  Note: Resizing is only supported for increasing storage size (not decreasing).
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @typedoc "Simplified PVC specification"
  @type spec :: %{
          required(:size) => String.t(),
          optional(:access_mode) => String.t()
        }

  @default_access_mode "ReadWriteOnce"

  @doc """
  Creates a PVC.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, spec) do
    req = create_req(kubeconfig)
    manifest = build_manifest(namespace, name, spec)

    case Kubereq.apply(req, manifest, "fluxvale") do
      {:ok, %{status: 201, body: body}} ->
        Logger.debug("Created PVC: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        Logger.debug("Updated PVC: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets a PVC by namespace and name.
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
  Upserts a PVC. Only supports increasing storage size (resize).

  Creates the PVC if it doesn't exist, updates it if it does.
  This is a Server-Side Apply operation.
  """
  @spec upsert(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def upsert(kubeconfig, namespace, name, spec) do
    create(kubeconfig, namespace, name, spec)
  end

  @doc """
  Deletes a PVC.

  **Warning**: This permanently deletes the associated data.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig)

    case Kubereq.delete(req, namespace, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted PVC: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("PVC deletion initiated: #{namespace}/#{name}")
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
  Gets the PVC status phase.

  Returns `{:ok, phase}` where phase is one of:
  - `"Pending"` - PVC is pending provisioning
  - `"Bound"` - PVC is bound to a PV
  - `"Lost"` - PVC has lost its PV
  - `nil` - Phase not available
  """
  @spec status(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, String.t() | nil} | {:error, Error.t()}
  def status(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, pvc} ->
        phase = get_in(pvc, ["status", "phase"])
        {:ok, phase}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Waits for a PVC to be bound.

  Options:
  - `:timeout_ms` - Maximum time to wait (default: 120000)
  - `:poll_interval_ms` - Polling interval (default: 2000)
  """
  @spec wait_for_bound(Kubereq.Kubeconfig.t(), String.t(), String.t(), keyword()) ::
          :ok | {:error, Error.t()}
  def wait_for_bound(kubeconfig, namespace, name, opts \\ []) do
    timeout = Keyword.get(opts, :timeout_ms, 120_000)
    interval = Keyword.get(opts, :poll_interval_ms, 2_000)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_wait_for_bound(kubeconfig, namespace, name, deadline, interval)
  end

  # Note: Process.sleep is used here for polling the Kubernetes API.
  # This is a legitimate use case - we're waiting for an external resource
  # (K8s PVC) to reach the "Bound" state. Process.monitor/1 doesn't apply
  # here as there's no Elixir process to monitor - we must poll the API.
  defp do_wait_for_bound(kubeconfig, namespace, name, deadline, interval) do
    case status(kubeconfig, namespace, name) do
      {:ok, "Bound"} ->
        :ok

      {:ok, status} ->
        now = System.monotonic_time(:millisecond)

        if now >= deadline do
          {:error,
           Error.timeout(
             "Timeout waiting for PVC #{namespace}/#{name} to be bound. " <>
               "Status: #{status || "unknown"}"
           )}
        else
          Process.sleep(interval)
          do_wait_for_bound(kubeconfig, namespace, name, deadline, interval)
        end

      {:error, error} ->
        {:error, error}
    end
  end

  # Private helpers

  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "v1",
      kind: "PersistentVolumeClaim"
    )
  end

  defp build_manifest(namespace, name, spec) do
    size = spec.size
    access_mode = Map.get(spec, :access_mode, @default_access_mode)

    %{
      "apiVersion" => "v1",
      "kind" => "PersistentVolumeClaim",
      "metadata" => %{
        "name" => name,
        "namespace" => namespace,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "spec" => %{
        "accessModes" => [access_mode],
        "resources" => %{
          "requests" => %{
            "storage" => size
          }
        }
      }
    }
  end
end
