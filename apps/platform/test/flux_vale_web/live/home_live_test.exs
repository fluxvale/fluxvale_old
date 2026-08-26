defmodule FluxValeWeb.HomeLiveTest do
  @moduledoc """
  Covers the #387 rendering substrate: `/` renders as a LiveView inside the
  public layout, with the marketing placeholder content and token-driven
  classes present.
  """
  use FluxValeWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders the marketing placeholder inside the public layout", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/")

    assert html =~ "Managed hosting for open source applications."
    assert html =~ "Sign in"
    assert html =~ "bg-brand-gradient"
    # footer identity + legal nav
    assert html =~ "Operated by Terence Ponce, Philippines"
    assert html =~ ~s(href="/privacy")
  end
end
