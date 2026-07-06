defmodule FluxVale.Clients.K8s.Resources.Certificate do
  @moduledoc """
  CRUD operations for cert-manager `Certificate` CRDs.

  Used to issue per-domain TLS certificates for custom domains. Unlike the
  platform wildcard certs (DNS-01 / Cloudflare), custom-domain certs use the
  HTTP-01 ClusterIssuer (`letsencrypt-production-http01`), since we do not
  control the user's DNS and therefore cannot perform DNS-01.

  ## Simplified Spec Format

      %{
        domain: "myapp.example.com",                 # Required: the DNS name to certify
        secret_name: "myapp-example-com-tls",        # Required: K8s Secret cert-manager writes to
        issuer: "letsencrypt-production-http01",     # Required: ClusterIssuer name
        issuer_kind: "ClusterIssuer"                 # Optional (default "ClusterIssuer")
      }

  The resulting `Certificate` CRD lives in the pod's app namespace; Traefik's
  custom-domain IngressRoute references `secret_name` via `tls.secretName`,
  identical to how the wildcard cert is referenced for subdomains.
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @default_issuer_kind "ClusterIssuer"

  @typedoc "Simplified certificate specification"
  @type spec :: %{
          required(:domain) => String.t(),
          required(:secret_name) => String.t(),
          required(:issuer) => String.t(),
          optional(:issuer_kind) => String.t()
        }

  @doc """
  Creates (or server-side-applies) a Certificate CRD.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, spec) do
    req = create_req(kubeconfig)
    manifest = build_manifest(namespace, name, spec)

    case Kubereq.apply(req, manifest, "fluxvale") do
      {:ok, %{status: 201, body: body}} ->
        Logger.debug("Created certificate: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        Logger.debug("Updated certificate: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets a Certificate by namespace and name.
  """
  @spec get(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, map()} | {:error, Error.t()}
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
  Deletes a Certificate.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig)

    case Kubereq.delete(req, namespace, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted certificate: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("Certificate deletion initiated: #{namespace}/#{name}")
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
  Returns the Ready condition status of a Certificate (`"True"` / `"False"` / `nil`).

  cert-manager sets `.status.conditions[].type == "Ready"`. This is the
  reconciliation target for the deferred `verified → active` transition.
  """
  @spec ready_status(Kubereq.Kubeconfig.t(), String.t(), String.t()) ::
          {:ok, String.t() | nil} | {:error, Error.t()}
  def ready_status(kubeconfig, namespace, name) do
    case get(kubeconfig, namespace, name) do
      {:ok, %{"status" => %{"conditions" => conditions}}} when is_list(conditions) ->
        {:ok, find_ready(conditions)}

      {:ok, _no_status} ->
        {:ok, nil}

      {:error, error} ->
        {:error, error}
    end
  end

  # Private helpers

  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "cert-manager.io/v1",
      kind: "Certificate"
    )
  end

  defp build_manifest(namespace, name, spec) do
    issuer_kind = Map.get(spec, :issuer_kind, @default_issuer_kind)

    %{
      "apiVersion" => "cert-manager.io/v1",
      "kind" => "Certificate",
      "metadata" => %{
        "name" => name,
        "namespace" => namespace,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "spec" => %{
        "secretName" => spec.secret_name,
        "issuerRef" => %{
          "name" => spec.issuer,
          "kind" => issuer_kind
        },
        "dnsNames" => [spec.domain]
      }
    }
  end

  defp find_ready(conditions) do
    case Enum.find(conditions, fn c -> c["type"] == "Ready" end) do
      %{"status" => status} when is_binary(status) -> status
      _other -> nil
    end
  end
end
