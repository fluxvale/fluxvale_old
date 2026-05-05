defmodule FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain do
  @moduledoc """
  Generates URL-safe slug and subdomain using the Haikunator format.

  Consistent with Fly.io and Heroku app naming conventions:
  - Random adjective + noun + 4-digit number
  - Memorable and URL-friendly
  - Examples: hidden-waterfall-1234, crimson-breeze-5678

  Format: <adjective>-<noun>-<4-digit-number>
  """

  use Ash.Resource.Change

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
    # Generate a unique haikunator-style slug
    # Name is no longer used for slug generation - we create random memorable names
    slug = generate_haikunate_slug()
    subdomain = slug

    changeset
    |> Ash.Changeset.force_change_attribute(:slug, slug)
    |> Ash.Changeset.force_change_attribute(:subdomain, subdomain)
  end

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
