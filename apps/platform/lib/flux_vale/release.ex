# This module is only used by the release binary for production database
# migrations. It is not testable in the ExUnit test suite because it
# requires a running release environment without Mix installed.
defmodule FluxVale.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed. PAT mint/revoke are thin I/O shells over `FluxVale.Identity` —
  the business logic lives there and is unit-tested; this module only handles
  stdout/stderr and exit codes for operator scripting.
  """

  @app :flux_vale

  @spec migrate() :: :ok
  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _repo, _migration_result} =
        Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    :ok
  end

  @spec rollback(module(), integer()) :: :ok
  def rollback(repo, version) do
    load_app()

    {:ok, _repo, _migration_result} =
      Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))

    :ok
  end

  @spec seed() :: :ok
  def seed do
    load_app()

    for repo <- repos() do
      {:ok, _repo, _result} =
        Ecto.Migrator.with_repo(repo, fn _repo ->
          FluxVale.Seeds.run()
        end)
    end

    :ok
  end

  @doc """
  Mints a long-lived PAT for the user with the given email and prints it once
  to stdout. Exits non-zero on failure (user not found / minting error).

      bin/fluxvale rpc 'FluxVale.Release.create_pat("smoke@fluxvale.com")'
  """
  @spec create_pat(String.t()) :: :ok
  def create_pat(email) do
    with_repo(fn ->
      case FluxVale.Identity.create_pat(email) do
        {:ok, token} -> IO.write(token <> "\n")
        {:error, reason} -> fail(format_pat_error(reason))
      end
    end)
  end

  @doc """
  Revokes a PAT so it no longer authenticates. Exits non-zero if revocation
  fails. Note: revocation only invalidates the bearer token — the owner's web
  (OIDC) session, if any, is unaffected.

      bin/fluxvale rpc 'FluxVale.Release.revoke_pat("<token>")'
  """
  @spec revoke_pat(String.t()) :: :ok
  def revoke_pat(token) do
    with_repo(fn ->
      case FluxVale.Identity.revoke_pat(token) do
        :ok -> IO.write("Token revoked\n")
        {:error, reason} -> fail("Failed to revoke token: #{inspect(reason)}")
      end
    end)
  end

  defp with_repo(fun) do
    load_app()

    for repo <- repos() do
      {:ok, _repo, _result} = Ecto.Migrator.with_repo(repo, fun)
    end

    :ok
  end

  defp format_pat_error(:not_found), do: "No user found with that email"
  defp format_pat_error(:token_generation_failed), do: "Failed to generate token"

  @spec fail(binary()) :: no_return
  defp fail(message) do
    IO.write(:stderr, message <> "\n")
    System.halt(1)
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    # Many platforms require SSL when connecting to the database
    Application.ensure_all_started(:ssl)
    Application.ensure_loaded(@app)
  end
end
