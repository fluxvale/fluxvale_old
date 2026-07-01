defmodule FluxVale.Infrastructure.Pod.DeriveFromAppVersion do
  @moduledoc """
  Derives `image`, `port`, and default env vars from the selected AppVersion on
  the create action.

  When `app_version_id` is provided, loads the AppVersion and force-sets `image`
  and `port` from it, overriding any client-sent values. This ensures the pod's
  image and port always match the catalog app version, not user input.

  It also merges the AppVersion's `default_env_vars` under the user-provided
  `env_vars` (user values take precedence). The merged map is validated against
  the AppVersion's `configurable_env_vars` schema by the
  `ValidateEnvVarsAgainstSchema` validation, which runs after changes.

  When `app_version_id` is nil (manual/custom path), this change is a no-op —
  client-sent `image`, `port`, and `env_vars` pass through unchanged.
  """

  use Ash.Resource.Change

  alias FluxVale.Catalog.AppVersion

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    app_version_id = Ash.Changeset.get_attribute(changeset, :app_version_id)

    if app_version_id do
      case AppVersion.get_by_id(app_version_id, authorize?: false) do
        {:ok, version} ->
          changeset
          |> Ash.Changeset.force_change_attribute(:image, version.image)
          |> Ash.Changeset.force_change_attribute(:port, version.port)
          |> merge_default_env_vars(version.default_env_vars)

        # get_by_id wraps NotFound in Ash.Error.Invalid; for MVP, all errors
        # from this lookup are treated as "version not found" since a DB
        # failure would crash before reaching this catch-all.
        {:error, _not_found} ->
          Ash.Changeset.add_error(changeset,
            field: :app_version_id,
            message: "selected app version not found"
          )
      end
    else
      changeset
    end
  end

  defp merge_default_env_vars(changeset, defaults) when map_size(defaults) == 0 do
    changeset
  end

  defp merge_default_env_vars(changeset, defaults) do
    user_env_vars = Ash.Changeset.get_attribute(changeset, :env_vars) || %{}
    # User values override defaults.
    merged = Map.merge(defaults, user_env_vars)
    Ash.Changeset.force_change_attribute(changeset, :env_vars, merged)
  end
end
