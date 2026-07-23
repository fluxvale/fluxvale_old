defmodule FluxValeWeb.Plugs.RawBody do
  @moduledoc """
  Body reader for `Plug.Parsers` that retains the raw request body in
  `conn.assigns.raw_body` for downstream consumers.

  Needed by the Dodo webhook controller: signature verification requires the
  exact bytes Dodo sent, but Plug.Parsers consumes the body when parsing JSON.
  This reader captures those bytes as a side-effect of the normal parse flow.

  ## Cost

  Only invoked for requests that Plug.Parsers actually parses (JSON/urlencoded/
  multipart POSTs). GETs and unmatched content-types skip it entirely. The
  stored body is just a reference into the same buffer Plug.Parsers already
  holds — no extra copy.

  ## Wiring

  Configured via `Plug.Parsers`' `body_reader:` option in `endpoint.ex`:

      plug Plug.Parsers,
        parsers: [:urlencoded, :multipart, :json, ...],
        body_reader: {FluxValeWeb.Plugs.RawBody, :read_body, []}

  See `apps/platform/lib/flux_vale_web/endpoint.ex`.
  """

  @spec read_body(Plug.Conn.t(), keyword()) ::
          {:ok, binary(), Plug.Conn.t()} | {:more, binary(), Plug.Conn.t()}
  def read_body(conn, opts) do
    {:ok, body, conn} = Plug.Conn.read_body(conn, opts)
    {:ok, body, Plug.Conn.assign(conn, :raw_body, body)}
  end
end
