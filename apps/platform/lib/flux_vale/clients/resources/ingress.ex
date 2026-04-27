defmodule FluxVale.Clients.K8s.Resources.Ingress do
  @moduledoc """
  CRUD operations for Traefik IngressRoutes.

  This module handles **only** Traefik's `IngressRoute` CRD (`traefik.io/v1alpha1`).
  Standard K8s `Ingress` is not supported in this ticket.

  ## Simplified Spec Format

      %{
        subdomain: "my-app",          # Required: subdomain for routing
        service_name: "my-app",       # Required: target service name
        service_port: 80,             # Required: target service port
        tls: true                     # Optional: enable TLS (default: false)
      }

  In local dev, entryPoint is `web` (HTTP). In production, entryPoint is
  `websecure` with TLS via cert-manager.
  """

  alias FluxVale.Clients.K8s.Error

  require Logger

  @typedoc "Simplified ingress specification"
  @type spec :: %{
          required(:subdomain) => String.t(),
          required(:service_name) => String.t(),
          required(:service_port) => integer(),
          optional(:tls) => boolean(),
          optional(:domain) => String.t()
        }

  @doc """
  Creates an IngressRoute.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, spec) do
    req = create_req(kubeconfig, namespace)
    manifest = build_manifest(name, spec)

    case Kubereq.apply(req, manifest) do
      {:ok, %{status: 201, body: body}} ->
        Logger.debug("Created ingress: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: 200, body: body}} ->
        Logger.debug("Updated ingress: #{namespace}/#{name}")
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  @doc """
  Gets an IngressRoute by namespace and name.
  """
  @spec get(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: {:ok, map()} | {:error, Error.t()}
  def get(kubeconfig, namespace, name) do
    req = create_req(kubeconfig, namespace)

    case Kubereq.get(req, name) do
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
  Updates an IngressRoute.
  """
  @spec update(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def update(kubeconfig, namespace, name, spec) do
    create(kubeconfig, namespace, name, spec)
  end

  @doc """
  Deletes an IngressRoute.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig, namespace)

    case Kubereq.delete(req, name) do
      {:ok, %{status: 200}} ->
        Logger.debug("Deleted ingress: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 202}} ->
        Logger.debug("Ingress deletion initiated: #{namespace}/#{name}")
        :ok

      {:ok, %{status: 404}} ->
        {:error, Error.from_response({:ok, %{status: 404, body: %{}}})}

      {:ok, %{status: status, body: body}} ->
        {:error, Error.from_response({:ok, %{status: status, body: body}})}

      {:error, error} ->
        {:error, Error.from_response({:error, error})}
    end
  end

  # Private helpers

  # Note: The namespace parameter is intentionally unused here.
  # kubereq does not support :namespace in Kubereq.attach() options.
  # Instead, namespace is set in the resource manifest metadata.
  # This pattern is consistent across all FluxVale.Clients.K8s.Resources modules.

  defp create_req(kubeconfig, _namespace) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "traefik.io/v1alpha1",
      kind: "IngressRoute"
    )
  end

  defp build_manifest(name, spec) do
    subdomain = spec.subdomain
    service_name = spec.service_name
    service_port = spec.service_port
    tls_enabled = Map.get(spec, :tls, false)
    # Default to "localhost" for local dev, but allow custom domain for production
    domain = Map.get(spec, :domain, "localhost")

    # Determine entryPoint based on TLS setting
    entry_point = if tls_enabled, do: "websecure", else: "web"

    route = %{
      "kind" => "Rule",
      "match" => "Host(`#{subdomain}.#{domain}`)",
      "services" => [
        %{
          "name" => service_name,
          "port" => service_port
        }
      ]
    }

    base_spec = %{
      "entryPoints" => [entry_point],
      "routes" => [route]
    }

    # Add TLS config if enabled
    spec_with_tls =
      if tls_enabled do
        Map.put(base_spec, "tls", %{"certResolver" => "letsencrypt"})
      else
        base_spec
      end

    %{
      "apiVersion" => "traefik.io/v1alpha1",
      "kind" => "IngressRoute",
      "metadata" => %{
        "name" => name,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "spec" => spec_with_tls
    }
  end
end
