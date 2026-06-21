# This module is only used by the release binary for production database
# migrations. It is not testable in the ExUnit test suite because it
# requires a running release environment without Mix installed.
defmodule FluxVale.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed.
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
          # seeds.exs is the seed script that calls FluxVale.Seeds.run/0.
          # Eval'd inside the repo process so Ash writes land in the right DB.
          seeds_path = Application.app_dir(@app, "priv/repo/seeds.exs")
          Code.eval_file(seeds_path)
        end)
    end

    :ok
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
