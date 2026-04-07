defmodule FluxVale.Identity.Secrets do
  @moduledoc """
  Secrets module for AshAuthentication token signing.

  Retrieves the signing secret from application configuration
  or environment variable.
  """
  use AshAuthentication.Secret

  @impl AshAuthentication.Secret
  def secret_for(AshAuthentication.TokenResource.Verifier, _resource, _opts, _context) do
    # Get token signing secret from env or config
    # Fallback for development - should be set in production
    secret =
      System.get_env("TOKEN_SIGNING_SECRET") ||
        Application.get_env(:flux_vale, :token_signing_secret) ||
        "development-signing-secret-do-not-use-in-production"

    {:ok, secret}
  end

  @impl AshAuthentication.Secret
  def secret_for(_other, _resource, _opts, _context) do
    {:ok, nil}
  end
end
