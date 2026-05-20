defmodule FluxVale.Secrets do
  @moduledoc """
  Secrets manager for FluxVale platform.

  Provides a unified interface for loading secrets across environments:
  - **Development/Test**: Reads from environment variables (System.get_env/1)
  - **Production**: Reads from fnox (Bitwarden Secrets Manager) via the fnox CLI

  Secrets are cached in the application environment after first retrieval
  to avoid repeated CLI round-trips.

  ## Configuration

  In `config/runtime.exs`, use this module instead of `System.get_env/1`:

      database_url =
        FluxVale.Secrets.get("DATABASE_URL") ||
          raise "DATABASE_URL is missing"

  ## fnox.toml

  The `infra/secrets/fnox.toml` file defines secret references to Bitwarden
  Secrets Manager. In production, `fnox get SECRET_KEY_BASE` resolves the
  actual secret value.

  ## Fallback

  If fnox is not available in production, the module falls back to
  `System.get_env/1` with a logged warning. This is a safety net, not
  a supported configuration.
  """

  require Logger

  @doc """
  Retrieves a secret by name.

  ## Production
  Calls `fnox get <name>` and caches the result in the application
  environment under `:flux_vale, :secrets_cache`.

  ## Development/Test
  Falls back to `System.get_env/1`.

  ## Returns
  - The secret value as a string
  - `nil` if the secret is not found
  """
  @spec get(String.t()) :: String.t() | nil
  def get(name) when is_binary(name) do
    if prod_env?() do
      get_from_fnox(name)
    else
      System.get_env(name)
    end
  end

  @doc """
  Retrieves a secret by name, raising if it's not found.
  """
  @spec get!(String.t()) :: String.t()
  def get!(name) when is_binary(name) do
    case get(name) do
      nil ->
        raise """
        Secret #{name} is missing.
        In production, ensure it is defined in fnox.toml and accessible via Bitwarden SM.
        In development, set it as an environment variable.
        """

      value ->
        value
    end
  end

  @spec prod_env?() :: boolean()
  defp prod_env? do
    # Mix is not available in release builds, so we check if it's loaded.
    # In dev/test, Mix is present; in production releases, it is not.
    # Can be overridden via Application env for testing.
    case Application.get_env(:flux_vale, :secrets_env_override) do
      nil -> not Code.ensure_loaded?(Mix)
      :prod -> true
      _other -> false
    end
  end

  @spec get_from_fnox(String.t()) :: String.t() | nil
  defp get_from_fnox(name) do
    cache_key = {:secret, name}

    case Application.get_env(:flux_vale, :secrets_cache, %{})[cache_key] do
      nil ->
        value = fetch_from_fnox(name)

        if value do
          cache = Application.get_env(:flux_vale, :secrets_cache, %{})
          Application.put_env(:flux_vale, :secrets_cache, Map.put(cache, cache_key, value))
        end

        value

      cached_value ->
        cached_value
    end
  end

  @spec fetch_from_fnox(String.t()) :: String.t() | nil
  defp fetch_from_fnox(name) do
    executable = Application.get_env(:flux_vale, :fnox_executable, "fnox")

    try do
      case System.cmd(executable, ["get", name], stderr_to_stdout: true) do
        {value, 0} ->
          String.trim(value)

        {error, _exit_code} ->
          Logger.warning("fnox get #{name} failed: #{String.trim(error)}")
          fallback = System.get_env(name)

          if fallback do
            Logger.warning("Falling back to environment variable for #{name} (not recommended in production)")
          end

          fallback
      end
    rescue
      ErlangError ->
        Logger.warning("fnox executable not found: #{executable}")
        System.get_env(name)
    end
  end
end
