defmodule FluxVale.Infrastructure.Pod.ResolveClusterFromRegion do
  @moduledoc """
  Resolves a cluster from a `region` argument on the create action.

  When `cluster_id` is already set (client sent it directly), this change is a
  no-op — the explicit cluster wins. When only `region` is provided, the active
  cluster matching that region is looked up and `cluster_id` is set from it.
  If neither is provided, an error is added (the `belongs_to :cluster` with
  `allow_nil? false` validation also catches this downstream).

  Must run before `GenerateSlugAndSubdomain`, which reads `cluster_id` to
  enforce per-cluster slug uniqueness.
  """

  use Ash.Resource.Change

  alias FluxVale.Infrastructure.Cluster

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    cluster_id = Ash.Changeset.get_attribute(changeset, :cluster_id)
    region = normalize_region(Ash.Changeset.get_argument(changeset, :region))

    cond do
      cluster_id ->
        changeset

      region ->
        case find_cluster_by_region(region) do
          {:ok, cluster} ->
            Ash.Changeset.force_change_attribute(changeset, :cluster_id, cluster.id)

          {:error, :not_found} ->
            Ash.Changeset.add_error(changeset,
              field: :region,
              message: "no active cluster found for region \"#{region}\""
            )

          # coveralls-ignore-start - defensive: DB errors propagate, not masked as not-found
          {:error, reason} ->
            Ash.Changeset.add_error(changeset, reason)
            # coveralls-ignore-stop
        end

      true ->
        Ash.Changeset.add_error(changeset,
          field: :cluster_id,
          message: "must select a cluster or region"
        )
    end
  end

  defp normalize_region(nil), do: nil

  defp normalize_region(value) do
    trimmed = String.trim(value)
    unless trimmed == "", do: trimmed
  end

  defp find_cluster_by_region(region) do
    import Ash.Query

    # Only one active cluster per region is expected for MVP. If multiple
    # exist (blue/green, misconfiguration), the oldest wins deterministically.
    result =
      Cluster
      |> filter(region == ^region and status == :active)
      |> sort(inserted_at: :asc)
      |> limit(1)
      |> Ash.read(authorize?: false)

    case result do
      {:ok, [cluster | _rest]} -> {:ok, cluster}
      {:ok, []} -> {:error, :not_found}
      # coveralls-ignore-next-line - defensive: DB connection errors propagate, not masked as not-found
      {:error, _reason} = error -> error
    end
  end
end
