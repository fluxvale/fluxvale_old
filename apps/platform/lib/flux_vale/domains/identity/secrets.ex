defmodule FluxVale.Identity.Secrets do
  @moduledoc """
  Secrets module for AshAuthentication token signing.

  Retrieves the signing secret from application configuration
  or environment variable.
  """
  use AshAuthentication.Secret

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
  def secret_for(_other, _resource, _opts, _context) do
    :error
  end
end
