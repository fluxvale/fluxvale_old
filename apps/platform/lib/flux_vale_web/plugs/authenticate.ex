defmodule FluxValeWeb.Plugs.Authenticate do
  @moduledoc """
  Plug to authenticate requests using session cookies.

  Loads the current user from the session and assigns it to conn.assigns.current_user.
  """
  import Plug.Conn

  alias FluxVale.Identity.User

  @doc false
  @spec init(keyword) :: keyword
  def init(opts), do: opts

  @doc """
  Call the plug - loads user from session and assigns to conn.
  """
  @spec call(Plug.Conn.t(), keyword) :: Plug.Conn.t()
  def call(conn, _opts) do
    user = get_user_from_session(conn)
    assign(conn, :current_user, user)
  end

  defp get_user_from_session(conn) do
    case get_session(conn, :user_id) do
      nil ->
        nil

      user_id ->
        case User.get_by_id(user_id) do
          {:ok, user} -> user
          {:error, _reason} -> nil
        end
    end
  end
end
