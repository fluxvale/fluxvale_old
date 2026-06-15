defmodule FluxVale.Identity.Changes.SetUserFromOidc do
  @moduledoc """
  Sets user attributes from OIDC user_info claims during registration.

  Extracts `sub`, `email`, and `email_verified` from the OIDC user_info
  argument and maps them to the User resource attributes.
  """
  use Ash.Resource.Change

  @impl Ash.Resource.Change
  def change(changeset, _opts, _context) do
    user_info = Ash.Changeset.get_argument(changeset, :user_info)
    oauth_tokens = Ash.Changeset.get_argument(changeset, :oauth_tokens)

    if id_token = oauth_tokens["id_token"] do
      Process.put(:oidc_id_token, id_token)
    end

    changeset
    |> set_oidc_sub(user_info)
    |> set_email(user_info)
    |> maybe_set_confirmed_at(user_info)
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

  defp maybe_set_confirmed_at(changeset, %{"email_verified" => true}) do
    Ash.Changeset.change_attribute(changeset, :confirmed_at, DateTime.utc_now())
  end

  defp maybe_set_confirmed_at(changeset, _user_info), do: changeset
end
