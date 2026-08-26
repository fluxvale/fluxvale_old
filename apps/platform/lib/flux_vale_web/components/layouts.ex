defmodule FluxValeWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use FluxValeWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="navbar px-4 sm:px-6 lg:px-8">
      <div class="flex-1">
        <a href="/" class="flex-1 flex w-fit items-center gap-2">
          <img src={~p"/images/logo.svg"} width="36" />
          <span class="text-sm font-semibold">v{Application.spec(:phoenix, :vsn)}</span>
        </a>
      </div>
      <div class="flex-none">
        <ul class="flex flex-column px-1 space-x-4 items-center">
          <li>
            <a href="https://phoenixframework.org/" class="btn btn-ghost">Website</a>
          </li>
          <li>
            <a href="https://github.com/phoenixframework/phoenix" class="btn btn-ghost">GitHub</a>
          </li>
          <li>
            <.theme_toggle />
          </li>
          <li>
            <a href="https://hexdocs.pm/phoenix/overview.html" class="btn btn-primary">
              Get Started <span aria-hidden="true">&rarr;</span>
            </a>
          </li>
        </ul>
      </div>
    </header>

    <main class="px-4 py-20 sm:px-6 lg:px-8">
      <div class="mx-auto max-w-2xl space-y-4">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Public (unauthenticated) layout — port of the SPA's `PublicLayout` (#387).

  Header (wordmark + sign-in) and footer (legal nav, contact, business
  identity) around the page content. Marketing landing and legal pages use
  this; authenticated pages use the app shell (ported in the #387 auth PR).

  Invoked as a `live_session` layout, which passes the LiveView's rendered
  content as `@inner_content` (LiveView Renderer contract — NOT an
  `inner_block` slot; attr/slot declarations don't apply to layout calls).
  """
  def public(assigns) do
    ~H"""
    <div class="min-h-screen bg-surface flex flex-col">
      <header class="border-b border-border">
        <div class="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <a href="/" aria-label="FluxVale home" class="flex items-center gap-2">
            <span class="text-xl font-semibold text-content">
              Flux<span class="text-primary">Vale</span>
            </span>
          </a>
          <a
            href="/login"
            class="inline-flex h-9 items-center rounded-md px-3 text-sm font-medium text-content-muted transition-colors hover:bg-surface-raised hover:text-content"
          >
            Sign in
          </a>
        </div>
      </header>

      <main class="flex-1">{@inner_content}</main>

      <footer class="border-t border-border bg-surface">
        <div class="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 py-8 flex flex-col gap-6">
          <div class="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <a href="/" aria-label="FluxVale home" class="flex items-center gap-2">
              <span class="text-xl font-semibold text-content">
                Flux<span class="text-primary">Vale</span>
              </span>
            </a>
            <nav aria-label="Footer" class="flex flex-wrap gap-x-6 gap-y-2 text-sm">
              <a href="/privacy" class="text-content-muted transition-colors hover:text-content">
                Privacy
              </a>
              <a href="/terms" class="text-content-muted transition-colors hover:text-content">
                Terms
              </a>
              <a href="/refund" class="text-content-muted transition-colors hover:text-content">
                Refund
              </a>
              <a href="/dmca" class="text-content-muted transition-colors hover:text-content">DMCA</a>
              <a
                href="/acceptable-use"
                class="text-content-muted transition-colors hover:text-content"
              >
                Acceptable Use
              </a>
              <a
                href="mailto:hello@fluxvale.com"
                class="text-content-muted transition-colors hover:text-content"
              >
                hello@fluxvale.com
              </a>
              <a
                href="https://github.com/FluxVale/fluxvale"
                class="text-content-muted transition-colors hover:text-content"
                target="_blank"
                rel="noreferrer"
              >
                GitHub
              </a>
            </nav>
          </div>
          <p class="text-sm text-content-muted">
            &copy; {Date.utc_today().year} FluxVale &middot; Operated by Terence Ponce, Philippines
          </p>
        </div>
      </footer>
    </div>
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
