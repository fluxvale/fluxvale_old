defmodule FluxVale.Infrastructure.Pod.ValidateEnvVarsAgainstSchema do
  @moduledoc """
  Validates user-provided env vars against the selected AppVersion's
  `configurable_env_vars` schema during pod create.

  Runs after `DeriveFromAppVersion`, so it validates the *merged* env_vars map
  (user values on top of `default_env_vars`). Checks:

  - **Required** schema fields are present and non-empty in the merged map.
  - **Type parseability** — values parse cleanly as their declared type. Since
    env_vars are always strings (enforced by `EnvVarValues`, required by K8s
    Secrets), this validates string values are parseable, without coercing:
      * `:string`  → always valid
      * `:integer` → `Integer.parse/1` succeeds with no leftover
      * `:boolean` → value is `"true"` or `"false"`

  The schema is persisted as jsonb, so keys and `type` values are **strings**
  (atoms do not survive serialization — see fluxvale-1pc.1). This validation
  reads string keys/types to match exactly what the DB returns.

  Only schema-declared fields are type-checked; unknown env vars pass through
  (they may be `default_env_vars` outside the configurable schema).
  """

  use Ash.Resource.Validation

  alias Ash.Error.Changes.InvalidAttribute
  alias Ash.Resource.Validation
  alias FluxVale.Catalog.AppVersion

  @impl Validation
  def init(_opts), do: {:ok, []}

  @impl Validation
  def validate(changeset, _opts, _context) do
    app_version_id = Ash.Changeset.get_attribute(changeset, :app_version_id)
    env_vars = Ash.Changeset.get_attribute(changeset, :env_vars) || %{}

    case AppVersion.get_by_id(app_version_id, authorize?: false) do
      {:ok, %{configurable_env_vars: schema} = _version} when schema != %{} ->
        do_validate(env_vars, schema)

      # No schema (empty map) or lookup miss → nothing to validate. A missing
      # version is already surfaced as an error by DeriveFromAppVersion.
      _other ->
        :ok
    end
  end

  defp do_validate(env_vars, schema) do
    errors =
      Enum.flat_map(schema, fn {field, spec} ->
        validate_field(field, spec, Map.get(env_vars, field))
      end)

    if Enum.empty?(errors) do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_field(field, spec, value) do
    required = spec["required"] == true
    type = spec["type"]

    cond do
      required and missing?(value) ->
        [required_error(field)]

      missing?(value) ->
        # Optional and absent → nothing to type-check.
        []

      not is_binary(value) ->
        # Non-string values are rejected by EnvVarValues ("must be strings").
        # Skip type-checking here to avoid a crash in Integer.parse/1 and to
        # not double-report the same problem.
        []

      true ->
        case check_type(type, value) do
          :ok -> []
          {:error, reason} -> [type_error(field, type, reason)]
        end
    end
  end

  defp missing?(nil), do: true
  defp missing?(""), do: true
  defp missing?(_value), do: false

  defp check_type("string", _value), do: :ok

  defp check_type("integer", value) do
    case Integer.parse(value) do
      {_n, ""} -> :ok
      _bad -> {:error, "must be a whole number"}
    end
  end

  defp check_type("boolean", value) when value in ["true", "false"], do: :ok
  defp check_type("boolean", _value), do: {:error, ~s(must be "true" or "false")}

  # coveralls-ignore-start - defensive: the loader rejects unknown types at
  # seed time, so an unknown type cannot reach here from persisted data.
  defp check_type(_unknown, _value), do: :ok
  # coveralls-ignore-stop

  defp required_error(field), do: InvalidAttribute.exception(field: :env_vars, message: "#{field} is required")

  defp type_error(field, _type, reason), do: InvalidAttribute.exception(field: :env_vars, message: "#{field} #{reason}")
end
