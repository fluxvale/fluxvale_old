defmodule FluxVale.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl Application
  def start(_type, _args) do
    # AshOban.config/2 scans the ash domains for triggers/scheduled actions and
    # registers their cron jobs into the base Oban config.
    ash_domains = Application.fetch_env!(:flux_vale, :ash_domains)
    oban_opts = Application.fetch_env!(:flux_vale, Oban)
    oban_config = AshOban.config(ash_domains, oban_opts)

    children = [
      FluxValeWeb.Telemetry,
      FluxVale.Identity.OidcTokenStore,
      FluxVale.Repo,
      {DNSCluster, query: Application.get_env(:flux_vale, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: FluxVale.PubSub},
      # Background job queue (must start after Repo)
      {Oban, oban_config},
      # Kubernetes client for managing cluster resources
      {FluxVale.Clients.K8s.Client, []},
      # Start to serve requests, typically the last entry
      FluxValeWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: FluxVale.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl Application
  def config_change(changed, _new, removed) do
    FluxValeWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
