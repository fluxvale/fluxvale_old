import Config

config :ash, policies: [show_policy_breakdowns?: true], disable_async?: true

# In test we don't send emails
config :flux_vale, FluxVale.Mailer, adapter: Swoosh.Adapters.Test

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :flux_vale, FluxVale.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "flux_vale_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :flux_vale, FluxValeWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "mTS9VkARkTdP1M1FKTTAeqyDjMR7w8T4sgZNDiHcVSfV+sehZxyF3EmQNQ2C0U4V",
  server: false

# Oban: run jobs inline during tests (no workers defined yet; harmless default)
config :flux_vale, Oban, testing: :inline

config :flux_vale, :authentik,
  client_id: "fluxvale-test",
  client_secret: "test-secret",
  base_url: "https://id.fluxvale.com",
  redirect_uri: "http://localhost:4002/auth"

# Kubernetes client disabled in test environment (enabled only for integration tests)
config :flux_vale, :k8s, enabled: false
config :flux_vale, :web_url, "http://localhost:3000"
config :flux_vale, dev_routes: true

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false
