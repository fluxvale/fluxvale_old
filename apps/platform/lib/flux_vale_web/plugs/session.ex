defmodule FluxValeWeb.Plugs.Session do
  @moduledoc false

  # Wraps Plug.Session to add a runtime :domain key from app config.
  # The base session options (including compile-time :secure flag) are
  # defined in FluxValeWeb.Endpoint. This plug adds the :domain key
  # at init time so the session cookie is shared across www and bare
  # domain in production.

  @behaviour Plug

  @base_options [
    store: :cookie,
    key: "_flux_vale_key",
    signing_salt: "t5BlndNE",
    encryption_salt: "vPq9kL2x",
    same_site: "Lax",
    http_only: true,
    secure: Application.compile_env(:flux_vale, :env) == :prod,
    max_age: 60 * 60 * 24 * 30
  ]

  @impl Plug
  def init(_opts) do
    Plug.Session.init(session_options())
  end

  @doc false
  @spec session_options :: keyword()
  def session_options do
    case Application.get_env(:flux_vale, :session_domain) do
      nil -> @base_options
      domain -> Keyword.put(@base_options, :domain, domain)
    end
  end

  @impl Plug
  def call(conn, session_opts) do
    Plug.Session.call(conn, session_opts)
  end
end
