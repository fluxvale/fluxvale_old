defmodule FluxVale.Seeds.CatalogData do
  @moduledoc """
  Declarative catalog seed data, loaded from `priv/repo/seeds/catalog_data.yaml`.

  Adding a new catalog app is purely additive: append a new entry to the YAML
  file. The seed logic in `FluxVale.Seeds.seed_catalog!/0` iterates over this
  data and performs get-or-update for each record, so re-running seeds is
  fully idempotent — existing records are updated to match the seed data.

  ## Type normalization

  YAML is lossy compared to Elixir literals. Two fields need explicit
  conversion at load time:

    * `default_cpu_cores` — stored as a quoted string (`"0.5"`) in the YAML
      to avoid float precision loss; converted to `Decimal` here.
    * `published_at` — stored as an ISO 8601 string; parsed to `DateTime`.

  `default_env_vars` defaults to `%{}` when omitted from the YAML.

  The YAML parser returns string keys; this module converts them to the
  atom-keyed maps that `FluxVale.Seeds` expects, mapping only the known
  field names (no `String.to_atom/1` on arbitrary input).
  """

  @spec entries :: [map()]
  def entries do
    :flux_vale
    |> :code.priv_dir()
    |> Path.join("repo/seeds/catalog_data.yaml")
    |> File.read!()
    |> YamlElixir.read_from_string!()
    |> Enum.map(&normalize_entry/1)
  end

  defp normalize_entry(%{"category" => category, "apps" => apps}) do
    %{category: normalize_category(category), apps: Enum.map(apps, &normalize_app/1)}
  end

  defp normalize_category(%{"name" => name, "slug" => slug, "description" => description}) do
    %{name: name, slug: slug, description: description}
  end

  defp normalize_app(app) do
    %{
      name: app["name"],
      slug: app["slug"],
      tagline: app["tagline"],
      description: app["description"],
      icon_url: app["icon_url"],
      source_url: app["source_url"],
      docs_url: app["docs_url"],
      versions: Enum.map(app["versions"], &normalize_version/1)
    }
  end

  defp normalize_version(version) do
    %{
      version: version["version"],
      image: version["image"],
      port: version["port"],
      default_env_vars: Map.get(version, "default_env_vars", %{}),
      default_cpu_cores: Decimal.new(version["default_cpu_cores"]),
      default_memory_mb: version["default_memory_mb"],
      default_storage_gb: version["default_storage_gb"],
      release_notes: version["release_notes"],
      published_at: parse_datetime!(version["published_at"])
    }
  end

  defp parse_datetime!(iso8601_string) do
    {:ok, datetime, _offset} = DateTime.from_iso8601(iso8601_string)
    datetime
  end
end
