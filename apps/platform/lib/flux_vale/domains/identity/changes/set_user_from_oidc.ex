defmodule FluxVale.Identity.Changes.SetUserFromOidc do
  @moduledoc """
  Sets user attributes from OIDC user_info claims during registration.

  Extracts `sub`, `email`, `email_verified`, and `preferred_username` from the
  OIDC user_info argument and maps them to the User resource attributes.
  """

  use Ash.Resource.Change

  alias FluxVale.Identity.OidcTokenStore

  # Username format mirrors the org slug (see Organization) so the personal org
  # can be named directly from it.
  @username_format ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    user_info = Ash.Changeset.get_argument(changeset, :user_info)
    oauth_tokens = Ash.Changeset.get_argument(changeset, :oauth_tokens)

    changeset
    |> set_oidc_sub(user_info)
    |> set_email(user_info)
    |> set_username(user_info)
    |> maybe_set_confirmed_at(user_info)
    |> capture_id_token(oauth_tokens)
  end

  # The ID token is captured after successful commit so that a rolled-back
  # registration doesn't leave a stale token. AuthPlug.handle_success/4
  # retrieves and removes it via OidcTokenStore.take/0.
  defp capture_id_token(changeset, oauth_tokens) do
    if id_token = oauth_tokens["id_token"] do
      Ash.Changeset.after_action(changeset, fn _changeset, user ->
        OidcTokenStore.put(id_token)
        {:ok, user}
      end)
    else
      changeset
    end
  end

  defp set_oidc_sub(changeset, user_info) do
    sub = user_info["sub"]

    if is_nil(sub) or sub == "" do
      Ash.Changeset.add_error(changeset,
        field: :oidc_sub,
        message: "OIDC sub claim required for registration"
      )
    else
      Ash.Changeset.change_attribute(changeset, :oidc_sub, sub)
    end
  end

  defp set_email(changeset, user_info) do
    email = user_info["email"]

    if is_nil(email) or email == "" do
      Ash.Changeset.add_error(changeset,
        field: :email,
        message: "Email required for registration"
      )
    else
      Ash.Changeset.change_attribute(changeset, :email, email)
    end
  end

  defp set_username(changeset, user_info) do
    case derive_username(user_info) do
      nil ->
        Ash.Changeset.add_error(changeset,
          field: :username,
          message: "could not derive a valid username from OIDC claims"
        )

      username ->
        Ash.Changeset.change_attribute(changeset, :username, username)
    end
  end

  # Derives a valid username from OIDC claims, in priority order:
  # preferred_username -> email local-part -> user-<first8(sub)>. Each candidate
  # is sanitized to the slug format; the first valid one wins.
  defp derive_username(user_info) do
    [
      user_info["preferred_username"],
      local_part(user_info["email"]),
      sub_prefix(user_info["sub"])
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.find_value(fn candidate ->
      sanitized = sanitize_username(candidate)
      if valid_username?(sanitized), do: sanitized
    end)
  end

  defp local_part(nil), do: nil

  defp local_part(email) when is_binary(email) do
    email
    |> String.split("@", parts: 2)
    |> hd()
  end

  defp sub_prefix(nil), do: nil

  defp sub_prefix(sub) when is_binary(sub) do
    "user-" <> String.slice(sub, 0, 8)
  end

  defp sanitize_username(raw) do
    raw
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9-]+/, "-")
    |> String.trim("-")
  end

  defp valid_username?(value) do
    len = String.length(value)
    len >= 3 and len <= 39 and Regex.match?(@username_format, value)
  end

  defp maybe_set_confirmed_at(changeset, %{"email_verified" => true}) do
    Ash.Changeset.change_attribute(changeset, :confirmed_at, DateTime.utc_now())
  end

  defp maybe_set_confirmed_at(changeset, _user_info), do: changeset
end
