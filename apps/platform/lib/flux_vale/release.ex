# This module is only used by the release binary for production database
# migrations. It is not testable in the ExUnit test suite because it
# requires a running release environment without Mix installed.
defmodule FluxVale.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed. PAT mint/revoke are thin I/O shells over the Identity resource
  actions (`User.mint_pat/1`, `Token.revoke/1`); the business logic lives there
  and is unit-tested. This module only handles stdout/stderr and exit codes for
  operator scripting.
  """

  alias FluxVale.Identity
  alias FluxVale.Identity.Token
  alias FluxVale.Identity.User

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
      case User.mint_pat(email, authorize?: false) do
        {:ok, token} -> IO.write(token <> "\n")
        {:error, %Ash.Error.Query.NotFound{}} -> fail("No user found with that email")
        {:error, reason} -> fail("Failed to generate token: #{inspect(reason)}")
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
      case Token.revoke(token, authorize?: false) do
        {:ok, _token_record} -> IO.write("Token revoked\n")
        {:error, reason} -> fail("Failed to revoke token: #{inspect(reason)}")
      end
    end)
  end

  @doc """
  Prunes expired token records from the database. Prints the count of deleted
  rows to stdout, or exits non-zero on failure.

      bin/fluxvale rpc 'FluxVale.Release.prune_tokens()'
  """
  @spec prune_tokens() :: :ok
  def prune_tokens do
    with_repo(fn ->
      case Identity.prune_expired_tokens(authorize?: false) do
        {:ok, count} -> IO.write("Pruned #{count} expired token(s)\n")
        {:error, reason} -> fail("Failed to prune tokens: #{inspect(reason)}")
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
