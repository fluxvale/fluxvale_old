defmodule FluxVale.Identity.Secrets do
  @moduledoc """
  Secrets module for AshAuthentication.

  Resolves token signing secrets and OIDC strategy configuration
  from environment variables or application config.
  """
  use AshAuthentication.Secret

  alias FluxVale.Identity.User

  @impl AshAuthentication.Secret
  def secret_for([:authentication, :tokens, :signing_secret], _resource, _opts, _context) do
    case System.get_env("TOKEN_SIGNING_SECRET") do
      secret when is_binary(secret) and secret != "" ->
        {:ok, secret}

      _nil_or_empty ->
        # coveralls-ignore-start - defensive: production hard-fail, would require prod env
        if Application.get_env(:flux_vale, :env) == :prod do
          raise "TOKEN_SIGNING_SECRET environment variable must be set in production"
        end

        # coveralls-ignore-stop

        # coveralls-ignore-start - defensive: fallback only for dev/test
        secret =
          Application.get_env(:flux_vale, :token_signing_secret) ||
            "development-signing-secret-do-not-use-in-production"

        # coveralls-ignore-stop

        {:ok, secret}
    end
  end

  @impl AshAuthentication.Secret
  def secret_for([:authentication, :strategies, :authentik, :client_id], User, _opts, _context) do
    fetch_env("AUTHENTIK_CLIENT_ID")
  end

  @impl AshAuthentication.Secret
  def secret_for([:authentication, :strategies, :authentik, :client_secret], User, _opts, _context) do
    fetch_env("AUTHENTIK_CLIENT_SECRET")
  end

  @impl AshAuthentication.Secret
  def secret_for([:authentication, :strategies, :authentik, :base_url], User, _opts, _context) do
    fetch_env("AUTHENTIK_BASE_URL")
  end

  @impl AshAuthentication.Secret
  def secret_for([:authentication, :strategies, :authentik, :redirect_uri], User, _opts, _context) do
    fetch_env("AUTHENTIK_REDIRECT_URI")
  end

  @impl AshAuthentication.Secret
  def secret_for(_other, _resource, _opts, _context) do
    :error
  end

  defp fetch_env(env_var) do
    case System.get_env(env_var) do
      value when is_binary(value) and value != "" ->
        {:ok, value}

      _nil_or_empty ->
        if Application.get_env(:flux_vale, :env) == :prod do
          raise "#{env_var} environment variable must be set in production"
        end

        resolve_from_config(env_var)
    end
  end

  defp resolve_from_config(env_var) do
    key = config_key_for_env(env_var)

    value =
      :flux_vale
      |> Application.get_env(:authentik, [])
      |> List.wrap()
      |> Keyword.get(key, default_for(key))

    if is_nil(value), do: :error, else: {:ok, value}
  end

  defp config_key_for_env("AUTHENTIK_CLIENT_ID"), do: :client_id
  defp config_key_for_env("AUTHENTIK_CLIENT_SECRET"), do: :client_secret
  defp config_key_for_env("AUTHENTIK_BASE_URL"), do: :base_url
  defp config_key_for_env("AUTHENTIK_REDIRECT_URI"), do: :redirect_uri
  defp config_key_for_env(_env_var), do: :base_url

  defp default_for(:client_id), do: nil
  defp default_for(:client_secret), do: nil
  defp default_for(:base_url), do: "http://localhost:9000"
  defp default_for(:redirect_uri), do: "http://localhost:4000/auth"
end
