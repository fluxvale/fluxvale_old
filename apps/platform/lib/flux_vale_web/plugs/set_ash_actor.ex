defmodule FluxValeWeb.Plugs.SetAshActor do
  @moduledoc """
  Sets the current user as the Ash actor for authorization.

  Must be used after FluxValeWeb.Plugs.Authenticate.
  """

  @spec init(keyword) :: keyword
  def init(opts), do: opts

  @spec call(Plug.Conn.t(), keyword) :: Plug.Conn.t()
  def call(conn, _opts) do
    Ash.PlugHelpers.set_actor(conn, conn.assigns[:current_user])
  end
end
