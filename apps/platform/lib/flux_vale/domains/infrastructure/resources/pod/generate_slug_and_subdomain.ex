defmodule FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain do
  @moduledoc """
  Generates URL-safe slug and subdomain using memorable word combinations.

  Similar to GitHub's repository name suggestions, this creates friendly,
  pronounceable slugs that are easy to share and remember.

  Format: <adjective>-<noun>-<4-digit-number>
  Example: silver-fox-4821, purple-mountain-7392
  """

  use Ash.Resource.Change

  # Common adjectives for memorable names
  @adjectives ~w(
    silver golden purple blue green red yellow orange
    happy calm brave bright swift clever wise gentle
    sunny rainy snowy dusty misty silent
  )

  # Nature and tech nouns
  @nouns ~w(
    fox wolf bear eagle hawk deer owl
    river mountain lake forest valley meadow
    star moon sun cloud sky wave
    crystal flame spark shadow echo
  )

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    # Generate a unique friendly slug
    # Name is no longer used for slug generation - we create random memorable names
    slug = generate_friendly_slug()
    subdomain = slug

    changeset
    |> Ash.Changeset.force_change_attribute(:slug, slug)
    |> Ash.Changeset.force_change_attribute(:subdomain, subdomain)
  end

  @doc """
  Generates a friendly, memorable slug in the format: adjective-noun-####

  Examples: silver-fox-4821, purple-mountain-7392, brave-eagle-1234
  """
  @spec generate_friendly_slug() :: String.t()
  def generate_friendly_slug do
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
