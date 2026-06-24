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
        tls: true,                    # Optional: enable TLS (default: false)
        tls_secret_name: "wildcard-fluxvale-app-tls",  # Optional: reference existing TLS secret
        cert_resolver: "letsencrypt"  # Optional: cert-manager resolver (used when no tls_secret_name)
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
          optional(:domain) => String.t(),
          optional(:tls_secret_name) => String.t(),
          optional(:cert_namespace) => String.t(),
          optional(:cert_resolver) => String.t()
        }

  @default_cert_resolver "letsencrypt"

  @doc """
  Creates an IngressRoute.
  """
  @spec create(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def create(kubeconfig, namespace, name, spec) do
    req = create_req(kubeconfig)
    manifest = build_manifest(namespace, name, spec)

    case Kubereq.apply(req, manifest, "fluxvale") do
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
  Upserts an IngressRoute.

  Creates the IngressRoute if it doesn't exist, updates it if it does.
  This is a Server-Side Apply operation.
  """
  @spec upsert(Kubereq.Kubeconfig.t(), String.t(), String.t(), spec()) ::
          {:ok, map()} | {:error, Error.t()}
  def upsert(kubeconfig, namespace, name, spec) do
    create(kubeconfig, namespace, name, spec)
  end

  @doc """
  Deletes an IngressRoute.
  """
  @spec delete(Kubereq.Kubeconfig.t(), String.t(), String.t()) :: :ok | {:error, Error.t()}
  def delete(kubeconfig, namespace, name) do
    req = create_req(kubeconfig)

    case Kubereq.delete(req, namespace, name) do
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

  defp create_req(kubeconfig) do
    Kubereq.attach(Req.new(),
      kubeconfig: kubeconfig,
      api_version: "traefik.io/v1alpha1",
      kind: "IngressRoute"
    )
  end

  defp build_manifest(namespace, name, spec) do
    subdomain = spec.subdomain
    service_name = spec.service_name
    service_port = spec.service_port
    tls_enabled = Map.get(spec, :tls, false)
    cert_resolver = Map.get(spec, :cert_resolver, @default_cert_resolver)
    tls_secret_name = Map.get(spec, :tls_secret_name)
    cert_namespace = Map.get(spec, :cert_namespace)
    # Default to "localhost" for local dev, but allow custom domain for production
    domain = Map.get(spec, :domain, "localhost")

    # Determine entryPoint based on TLS setting
    entry_point = if tls_enabled, do: "websecure", else: "web"

    # Escape backticks and backslashes in domain to prevent Traefik rule injection
    safe_domain = escape_traefik_value(domain)
    safe_subdomain = escape_traefik_value(subdomain)

    route = %{
      "kind" => "Rule",
      "match" => "Host(`#{safe_subdomain}.#{safe_domain}`)",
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

    # Add TLS config if enabled.
    # Prefer tls_secret_name (references a pre-existing wildcard cert) over
    # cert_resolver (which requests a new cert per subdomain — rate-limit risk).
    # When cert_namespace is set, append "@<namespace>" for Traefik cross-namespace
    # secret references (requires allowCrossNamespace enabled in Traefik).
    full_secret_name =
      case {tls_secret_name, cert_namespace} do
        {nil, _cert_ns} -> nil
        {name, nil} -> name
        {name, ns} -> "#{name}@#{ns}"
      end

    spec_with_tls =
      cond do
        not tls_enabled ->
          base_spec

        full_secret_name ->
          Map.put(base_spec, "tls", %{"secretName" => full_secret_name})

        true ->
          Map.put(base_spec, "tls", %{"certResolver" => cert_resolver})
      end

    %{
      "apiVersion" => "traefik.io/v1alpha1",
      "kind" => "IngressRoute",
      "metadata" => %{
        "name" => name,
        "namespace" => namespace,
        "labels" => %{
          "app.kubernetes.io/managed-by" => "fluxvale",
          "app.kubernetes.io/name" => name
        }
      },
      "spec" => spec_with_tls
    }
  end

  # Escape special characters in Traefik router rule values.
  # Backticks and backslashes can be used to inject additional rules.
  # See: https://doc.traefik.io/traefik/routing/routers/#rule
  defp escape_traefik_value(value) when is_binary(value) do
    value
    # Escape backslashes first
    |> String.replace("\\", "\\\\")
    # Escape backticks
    |> String.replace("`", "\\`")
  end
end
