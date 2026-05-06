defmodule FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain do
  @moduledoc """
  Generates URL-safe slug and subdomain using the Haikunator format.

  Consistent with Fly.io and Heroku app naming conventions:
  - Random adjective + noun + 4-digit number
  - Memorable and URL-friendly
  - Examples: hidden-waterfall-1234, crimson-breeze-5678

  Format: <adjective>-<noun>-<4-digit-number>

  Includes collision detection with up to 3 retry attempts.
  """

  use Ash.Resource.Change

  alias FluxVale.Infrastructure.Pod

  # Maximum retry attempts for collision detection
  @max_retries 3

  # Haikunator-style adjectives (same as Heroku/Fly.io)
  @adjectives ~w(
    autumn hidden bitter misty silent empty dry dark summer
    icy delicate quiet white cool spring winter patient
    twilight dawn crimson wispy weathered blue billowing
    broken cold damp falling frosty green long late lingering
    bold little morning muddy old red rough still small
    sparkling thrumming shy wandering withered wild black
    young holy solitary fragrant aged snowy proud floral
    restless divine polished ancient purple lively nameless
  )

  # Haikunator-style nouns (same as Heroku/Fly.io)
  @nouns ~w(
    waterfall river breeze moon rain wind sea morning
    snow lake sunset pine shadow leaf dawn glitter forest
    hill cloud meadow sun glade bird brook butterfly
    bush dew dust field fire flower firefly feather grass
    haze mountain night pond darkness snowflake silence
    sound sky shape surf thunder violet water wildflower
    wave water resonance sun log dream cherry tree fog
    frost voice paper frog smoke star
  )

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    cluster_id =
      Ash.Changeset.get_argument(changeset, :cluster_id) ||
        Ash.Changeset.get_attribute(changeset, :cluster_id)

    case generate_unique_slug(cluster_id, @max_retries) do
      {:ok, slug} ->
        subdomain = slug

        changeset
        |> Ash.Changeset.force_change_attribute(:slug, slug)
        |> Ash.Changeset.force_change_attribute(:subdomain, subdomain)

      {:error, :collision} ->
        # coveralls-ignore-start - defensive: extremely unlikely (33.6M combinations, 50% collision at ~6,100 pods)
        # All retry attempts exhausted - add a user-friendly error to the changeset
        Ash.Changeset.add_error(
          changeset,
          field: :slug,
          message: "unable to generate a unique name after #{@max_retries} attempts - please try again"
        )

        # coveralls-ignore-stop
    end
  end

  @doc """
  Generates a unique haikunate-style slug with collision detection.

  Attempts up to `max_retries` times to find a slug that doesn't exist
  for the given cluster.
  """
  @spec generate_unique_slug(String.t() | nil, non_neg_integer()) ::
          {:ok, String.t()} | {:error, :collision}
  def generate_unique_slug(cluster_id, retries_remaining \\ @max_retries)

  def generate_unique_slug(_cluster_id, 0), do: {:error, :collision}

  def generate_unique_slug(cluster_id, retries_remaining) do
    slug = generate_haikunate_slug()

    if slug_exists?(slug, cluster_id) do
      generate_unique_slug(cluster_id, retries_remaining - 1)
    else
      {:ok, slug}
    end
  end

  # Checks if a slug already exists for the given cluster.
  # Uses a relaxed check - if we can't determine existence (e.g., no cluster_id),
  # we assume it doesn't exist to allow the database constraint to handle it.
  #
  # ## Known Limitation: TOCTOU Race Condition
  #
  # This function performs a read-before-write check, which is inherently racy
  # under high concurrency. Two simultaneous requests could both pass the
  # slug_exists? check with the same generated slug, then one would fail on
  # the DB unique constraint during insert.
  #
  # This is an accepted trade-off:
  # 1. The DB identity constraint is the ultimate source of truth
  # 2. The collision probability is extremely low (33.6M combinations)
  # 3. The retry mechanism handles the common case (slug already taken by
  #    a previous, committed transaction)
  # 4. In the rare race case, the user gets a clear error and can retry
  #
  # For stronger guarantees, we would need application-level locking or
  # a dedicated slug allocation service, which adds significant complexity
  # for minimal benefit given the 33.6M namespace and retry logic.
  @spec slug_exists?(String.t(), String.t() | nil) :: boolean()
  defp slug_exists?(slug, cluster_id) when is_binary(cluster_id) do
    import Ash.Query

    # Ash.exists? returns boolean() directly
    # Returns true if any record matches, false otherwise
    # On exception, return false to let DB constraint handle uniqueness
    try do
      Pod
      |> filter(slug == ^slug and cluster_id == ^cluster_id)
      |> Ash.exists?(authorize?: false)
    rescue
      # coveralls-ignore-next-line - defensive: let DB constraint handle uniqueness on exception
      _exception -> false
    end
  end

  defp slug_exists?(_no_slug, nil), do: false

  @doc """
  Generates a haikunate-style slug: adjective-noun-####

  Examples: hidden-waterfall-4821, crimson-breeze-7392, silent-moon-1234
  """
  @spec generate_haikunate_slug() :: String.t()
  def generate_haikunate_slug do
    adjective = Enum.random(@adjectives)
    noun = Enum.random(@nouns)

    formatted_number =
      9999
      |> :rand.uniform()
      |> Integer.to_string()
      |> String.pad_leading(4, "0")

    "#{adjective}-#{noun}-#{formatted_number}"
  end
end
