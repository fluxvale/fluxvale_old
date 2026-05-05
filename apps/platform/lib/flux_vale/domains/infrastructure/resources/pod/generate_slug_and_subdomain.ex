defmodule FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain do
  @moduledoc """
  Generates URL-safe slug and subdomain from the pod name.

  This change automatically creates unique identifiers for the pod:
  - slug: Used for internal identification and namespace naming
  - subdomain: Used for external URL access

  Both are derived from the pod name with a random suffix to ensure uniqueness.
  """

  use Ash.Resource.Change

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    name = Ash.Changeset.get_attribute(changeset, :name)

    if is_nil(name) or name == "" do
      changeset
    else
      base_slug = generate_base_slug(name)
      random_suffix = generate_random_suffix()

      slug = "#{base_slug}-#{random_suffix}"
      subdomain = slug

      changeset
      |> Ash.Changeset.force_change_attribute(:slug, slug)
      |> Ash.Changeset.force_change_attribute(:subdomain, subdomain)
    end
  end

  @doc """
  Generates a URL-safe base slug from a name.
  Lowercase, replaces non-alphanumeric with hyphens, trims edges,
  and removes trailing hyphens to avoid double hyphens with suffix.
  """
  @spec generate_base_slug(String.t()) :: String.t()
  def generate_base_slug(name) do
    name
    |> String.downcase()
    |> String.trim()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.replace(~r/^-+|-+$/, "")
    # Extra trim of trailing hyphens
    |> String.replace(~r/-+$/, "")
  end

  @doc """
  Generates a 6-character random alphanumeric suffix.
  Only uses lowercase letters and numbers (no hyphens or special chars).
  """
  @spec generate_random_suffix() :: String.t()
  def generate_random_suffix do
    # Use only lowercase alphanumeric to avoid any issues
    chars = "abcdefghijklmnopqrstuvwxyz0123456789"
    char_list = String.graphemes(chars)

    Enum.map_join(1..6, fn _i -> Enum.random(char_list) end)
  end
end
