# This module is only used by the release binary for production database
# migrations. It is not testable in the ExUnit test suite because it
# requires a running release environment without Mix installed.
defmodule FluxVale.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed.
  """
  alias AshAuthentication.Jwt
  alias AshAuthentication.TokenResource.Actions

  require Logger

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
  Mints a long-lived personal-access-token (PAT) for the user with the given
  email and prints it once to stdout. Used by headless clients (Bruno smoke,
  the future CLI) as `Authorization: Bearer <token>`; revocation is via
  `revoke_pat/1`. Exits non-zero on failure (user not found / minting error).

      bin/fluxvale rpc 'FluxVale.Release.create_pat("smoke@fluxvale.com")'
  """
  @spec create_pat(String.t()) :: :ok
  def create_pat(email) do
    load_app()

    for repo <- repos() do
      {:ok, _repo, _result} =
        Ecto.Migrator.with_repo(repo, fn _repo ->
          email
          |> find_user()
          |> print_pat_for_user()
        end)
    end

    :ok
  end

  @doc """
  Revokes a PAT so it no longer authenticates. Exits non-zero if revocation
  fails, so operator scripts detect a still-live token. Note: revocation only
  invalidates the bearer token — the owner's web (OIDC) session, if any, is
  unaffected.

      bin/fluxvale rpc 'FluxVale.Release.revoke_pat("<token>")'
  """
  @spec revoke_pat(String.t()) :: :ok
  def revoke_pat(token) do
    load_app()

    for repo <- repos() do
      {:ok, _repo, _result} =
        Ecto.Migrator.with_repo(repo, fn _repo ->
          case Actions.revoke(FluxVale.Identity.Token, token) do
            :ok ->
              Logger.info("PAT revoked")
              IO.write("Token revoked\n")

            {:error, reason} ->
              Logger.warning("PAT revocation failed: #{inspect(reason)}")
              IO.write(:stderr, "Failed to revoke token: #{inspect(reason)}\n")
              System.halt(1)
          end
        end)
    end

    :ok
  end

  defp find_user(email) do
    import Ash.Query

    FluxVale.Identity.User
    |> filter(email == ^email)
    |> Ash.read_one(authorize?: false)
  end

  defp print_pat_for_user({:ok, nil}) do
    IO.write(:stderr, "No user found with that email\n")
    System.halt(1)
  end

  defp print_pat_for_user({:ok, user}) do
    # 365-day expiry; the default 7-day token lifetime is too short for a CLI/API key.
    # Revocation (revoke_pat/1) is the invalidation path.
    exp = DateTime.to_unix(DateTime.utc_now()) + 365 * 24 * 60 * 60

    case Jwt.token_for_user(user, %{"exp" => exp}) do
      {:ok, token, _claims} ->
        # Log the mint without the token value itself (never log credentials).
        Logger.info("PAT minted for user #{user.email}")
        IO.write(token <> "\n")

      :error ->
        IO.write(:stderr, "Failed to generate token\n")
        System.halt(1)
    end
  end

  defp print_pat_for_user({:error, reason}) do
    IO.write(:stderr, "Failed to look up user: #{inspect(reason)}\n")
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
