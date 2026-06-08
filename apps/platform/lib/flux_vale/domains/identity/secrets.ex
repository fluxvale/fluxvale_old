defmodule FluxVale.Identity.Secrets do
  @moduledoc """
  Secrets module for AshAuthentication token signing.

  Retrieves the signing secret from application configuration
  or environment variable.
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

        case Application.get_env(:flux_vale, :authentik, []) do
          config when is_list(config) ->
            key =
              env_var
              |> String.downcase()
              |> String.replace("authentik_", "")
              |> String.to_atom()

            {:ok, Keyword.get(config, key, "http://localhost:9000")}

          _no_config ->
            {:ok, "http://localhost:9000"}
        end
    end
  end
end
