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

  `configurable_env_vars` is a schema map keyed by env-var name (strings).
  Because the attribute is persisted as Postgres `jsonb`, it round-trips with
  string keys and string `type` values — atoms do not survive the round-trip.
  The loader therefore keeps everything as strings (matching what the DB
  returns and JSON:API emits) but validates the seed data against a fixed,
  known set of field names and `type` values (never `String.to_atom/1` on
  input). Unknown field names or `type` values raise at load time so
  malformed seed data fails loudly. Defaults to `%{}` when omitted.

  The YAML parser returns string keys; this module converts them to the
  atom-keyed maps that `FluxVale.Seeds` expects for the *top-level* version
  fields (`version`, `image`, …), mapping only the known field names (no
  `String.to_atom/1` on arbitrary input).
  """

  # Known inner field names of a configurable_env_vars entry. Used for
  # validation only — values are kept as the strings the jsonb round-trip
  # already produces.
  @configurable_env_var_fields MapSet.new(~w(label description type required default secret))

  # Known `type` values for a configurable_env_vars entry.
  @configurable_env_var_types MapSet.new(~w(string integer boolean))

  @spec entries :: [map()]
  def entries, do: entries(default_path())

  @doc """
  Parses catalog entries from a specific YAML file.

  The 1-arity exists so the schema normalization can be tested against
  fixture YAML without touching the real seed data.
  """
  @spec entries(Path.t()) :: [map()]
  def entries(path) do
    path
    |> File.read!()
    |> YamlElixir.read_from_string!()
    |> Enum.map(&normalize_entry/1)
  end

  defp default_path do
    :flux_vale
    |> :code.priv_dir()
    |> Path.join("repo/seeds/catalog_data.yaml")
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
      configurable_env_vars: normalize_configurable_env_vars(version),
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

  defp normalize_configurable_env_vars(version) do
    case Map.get(version, "configurable_env_vars") do
      nil ->
        %{}

      raw when is_map(raw) ->
        Map.new(raw, &validate_env_var_spec/1)

      other ->
        raise """
        configurable_env_vars must be a mapping of env-var names to spec maps, \
        got: #{inspect(other)}
        """
    end
  end

  # Validates a single configurable_env_vars entry. The spec is returned
  # unchanged (string keys, string `type`) so it matches the jsonb round-trip
  # and the JSON:API output downstream consumers see. We only reject unknown
  # field names / unsupported types so malformed seed data fails loudly.
  defp validate_env_var_spec({name, spec}) when is_binary(name) and is_map(spec) do
    Enum.each(spec, fn {key, _value} ->
      if !MapSet.member?(@configurable_env_var_fields, key) do
        raise """
        unknown configurable_env_vars field #{inspect(key)} for env var \
        #{inspect(name)}. Supported fields: \
        #{inspect(Enum.sort(MapSet.to_list(@configurable_env_var_fields)))}
        """
      end
    end)

    raw_type = Map.get(spec, "type")

    if !MapSet.member?(@configurable_env_var_types, raw_type) do
      raise """
      unknown configurable_env_vars type #{inspect(raw_type)} for env var \
      #{inspect(name)}. Supported types: \
      #{inspect(Enum.sort(MapSet.to_list(@configurable_env_var_types)))}
      """
    end

    {name, spec}
  end

  defp validate_env_var_spec({name, spec}) do
    raise """
    configurable_env_vars entry for #{inspect(name)} must be a spec map, \
    got: #{inspect(spec)}
    """
  end
end
