defmodule FluxValeWeb.HealthController do
  @moduledoc """
  Public health check endpoint for Kubernetes probes.

  Returns a simple 200 OK with `{"status": "ok"}` so that
  readiness / liveness / startup probes succeed without
  going through authentication.
  """
  use FluxValeWeb, :controller

  def check(conn, _params) do
    json(conn, %{status: "ok"})
  end
end
