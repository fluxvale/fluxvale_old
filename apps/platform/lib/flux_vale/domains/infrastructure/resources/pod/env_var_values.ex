defmodule FluxVale.Infrastructure.Pod.EnvVarValues do
  @moduledoc """
  Custom validation for environment variable values.

  K8s Secrets require all env vars to be strings. This validation ensures
  that the env_vars map contains only string keys and string values.
  """

  use Ash.Resource.Validation

  alias Ash.Resource.Validation

  @impl Validation
  def init(_opts), do: {:ok, []}

  @impl Validation
  def validate(changeset, _opts, _context) do
    case Ash.Changeset.get_attribute(changeset, :env_vars) do
      # coveralls-ignore-start - defensive: env_vars has default %{}, nil never occurs
      nil ->
        :ok

      # coveralls-ignore-stop

      env_vars when map_size(env_vars) == 0 ->
        :ok

      env_vars when is_map(env_vars) ->
        validate_all_strings(env_vars)

      # coveralls-ignore-start - defensive: type constraint ensures map, unreachable in practice
      _invalid ->
        {:error, "must be a map"}

        # coveralls-ignore-stop
    end
  end

  @impl Validation
  def atomic?, do: false

  @impl Validation
  def describe(_opts) do
    [
      message: "all env var keys and values must be strings",
      vars: []
    ]
  end

  defp validate_all_strings(env_vars) do
    invalid_entries =
      Enum.filter(env_vars, fn {key, value} ->
        not is_binary(key) or not is_binary(value)
      end)

    if Enum.empty?(invalid_entries) do
      :ok
    else
      invalid_keys = Enum.map(invalid_entries, fn {key, _value} -> inspect(key) end)

      {:error, "all env var keys and values must be strings (invalid keys: #{Enum.join(invalid_keys, ", ")})"}
    end
  end
end
