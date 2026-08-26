defmodule FluxValeWeb.HomeLive do
  @moduledoc """
  Placeholder marketing page for `/` — proves the LiveView rendering chain
  (socket, layouts, Tailwind tokens, fonts) in #387 PR 1.

  The real landing-page content ports in #388; this hero exists so the
  substrate is visually verifiable (brand gradient, Inter, semantic tokens,
  dark mode) before any real pages land on it.
  """
  use FluxValeWeb, :live_view

  def mount(_params, _session, socket), do: {:ok, socket}

  def render(assigns) do
    ~H"""
    <section class="bg-brand-gradient">
      <div class="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 py-24 sm:py-32">
        <h1 class="text-4xl sm:text-5xl font-bold tracking-tight text-on-primary">
          Managed hosting for open source applications.
        </h1>
        <p class="mt-6 max-w-2xl text-lg text-on-primary/80">
          Deploy catalog apps in one click, on infrastructure you never touch.
          This page is a placeholder — the real landing page is on the way.
        </p>
        <div class="mt-10 flex items-center gap-4">
          <a
            href="#"
            class="inline-flex h-10 items-center justify-center rounded-md bg-surface px-6 text-sm font-semibold text-primary transition-colors hover:bg-surface-raised"
          >
            Get started
          </a>
          <a
            href="https://github.com/FluxVale/fluxvale"
            class="inline-flex h-10 items-center justify-center rounded-md border border-on-primary/30 px-6 text-sm font-semibold text-on-primary transition-colors hover:bg-on-primary/10"
            target="_blank"
            rel="noreferrer"
          >
            GitHub
          </a>
        </div>
      </div>
    </section>
    """
  end
end
