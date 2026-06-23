defmodule FluxVale.Infrastructure.Pod.DeriveFromAppVersion do
  @moduledoc """
  Derives `image` and `port` from the selected AppVersion on the create action.

  When `app_version_id` is provided, loads the AppVersion and force-sets `image`
  and `port` from it, overriding any client-sent values. This ensures the pod's
  image and port always match the catalog app version, not user input.

  When `app_version_id` is nil (manual/custom path), this change is a no-op —
  client-sent `image` and `port` pass through unchanged.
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
end
