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

    changeset
    |> set_oidc_sub(user_info)
    |> set_email(user_info)
    |> maybe_set_confirmed_at(user_info)
    |> capture_id_token(oauth_tokens)
  end

  # AshAuthentication's OIDC callback invokes handle_success/4 in AuthPlug
  # without passing oauth_tokens, but we need the id_token for RP-initiated
  # logout. Since the change and the plug callback run in the same request
  # process, we use the process dictionary as a one-shot side channel.
  # handle_success MUST call Process.delete(:oidc_id_token) to clean up.
  # We use after_action so the token is only captured after a successful
  # commit — a rolled-back registration won't leave a stale token.
  defp capture_id_token(changeset, oauth_tokens) do
    if id_token = oauth_tokens["id_token"] do
      Ash.Changeset.after_action(changeset, fn _changeset, _user ->
        Process.put(:oidc_id_token, id_token)
        {:ok, []}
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

  defp maybe_set_confirmed_at(changeset, %{"email_verified" => true}) do
    Ash.Changeset.change_attribute(changeset, :confirmed_at, DateTime.utc_now())
  end

  defp maybe_set_confirmed_at(changeset, _user_info), do: changeset
end
