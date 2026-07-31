# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

import Config

config :ash,
  allow_forbidden_field_for_relationships_by_default?: true,
  include_embedded_source_by_default?: false,
  show_keysets_for_all_actions?: false,
  default_page_type: :keyset,
  policies: [no_filter_static_forbidden_reads?: false],
  keep_read_action_loads_when_loading?: false,
  default_actions_require_atomic?: true,
  read_action_after_action_hooks_in_order?: true,
  bulk_actions_default_to_errors?: true,
  transaction_rollback_on_error?: true,
  redact_sensitive_values_in_errors?: true,
  known_types: [AshPostgres.Timestamptz, AshPostgres.TimestamptzUsec],
  validate_domain_config_inclusion?: false,
  authorizers: [Ash.Policy.Authorizer]

# NOTE: authorize_update_destroy_with_error?: true doesn't work with Ash's policy
# system. Both relates_to_actor_via and expr() are applied at the data layer,
# filtering records before authorization runs. This results in 404 (not found) for
# non-owner access. True 403 would require loading without auth first, then
# checking separately - a significant architectural change.
config :ash_json_api,
  show_public_calculations_when_loaded?: false

# AshOban: we use the open-source Oban, not Oban Pro
config :ash_oban, :pro?, false

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  flux_vale: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :flux_vale, FluxVale.Mailer, adapter: Swoosh.Adapters.Local

# Configure the endpoint
config :flux_vale, FluxValeWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: FluxValeWeb.ErrorHTML, json: FluxValeWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: FluxVale.PubSub,
  live_view: [signing_salt: "XXK3UnyL"]

# Configure Oban job queue (base config; env-specific overrides merge on top)
# AshOban.config/2 (in application.ex) reads this and registers trigger cron schedules.
config :flux_vale, Oban,
  repo: FluxVale.Repo,
  queues: [deployments: 10, reconciler: 1, janitor: 1, metering: 1],
  plugins: [
    {Oban.Plugins.Cron,
     crontab: [
       {"0 3 * * *", FluxVale.Janitor.PruneExpiredTokens}
     ]}
  ]

# SFTPGo gateway client config (fluxvale-vfz). base_url is the gateway's
# in-cluster REST API; admin_password is set via runtime.exs in prod.
# gateway_host is the public SFTP hostname users enter in FileZilla/rclone.
config :flux_vale, :sftp_go,
  base_url: "http://sftpgo-gateway.platform.svc:8080",
  admin_username: "admin",
  admin_password: "admin",
  gateway_host: "sftp.fluxvale.test"

config :flux_vale,
  ecto_repos: [FluxVale.Repo],
  ash_domains: [
    FluxVale.Identity,
    FluxVale.Infrastructure,
    FluxVale.Catalog,
    FluxVale.Accounts,
    FluxVale.Billing
  ],
  welcome_credit_amount: 300,
  # Usage metering rates: credits per unit-hour (1 credit = 1 USD cent).
  # cpu = per core-hour, ram = per GB-hour, storage = per GB-hour.
  # Stored as strings so Decimal.new/1 in operations.ex parses them exactly
  # (avoiding float imprecision). Calibrated to RepoCloud parity on NetCup
  # RS 2000 G12 cost basis — see fluxvale-bzf.11. Revisit when adding larger
  # NetCup tiers, offsite backups, or a business SLA tier.
  usage_rates: [cpu: "0.1", ram: "0.1", storage: "0.01"],
  # Dodo Payments integration (fluxvale-bzf.3).
  # Test mode by default; flip DODO_API_BASE_URL via env in runtime.exs to live.
  # Credit packages map integer credit amounts → Dodo product IDs. The 4
  # product IDs below are placeholders — replace with real IDs from the Dodo
  # dashboard after creating each product manually (see
  # docs/beads/fluxvale-bzf/fluxvale-bzf.3.md).
  dodo_api_base_url: "https://test.dodopayments.com",
  dodo_return_url: "http://localhost:3000/billing",
  dodo_brand_id: nil,
  dodo_credit_packages: %{
    500 => "prod_replace_me_5",
    1000 => "prod_replace_me_10",
    2500 => "prod_replace_me_25",
    5000 => "prod_replace_me_50"
  },
  generators: [timestamp_type: :utc_datetime]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Register JSON:API MIME type for proper content-type handling
# Both json and json-api formats need to be registered
config :mime, :types, %{
  "application/vnd.api+json" => ["json-api"],
  "application/json" => ["json"]
}

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

config :spark,
  formatter: [
    remove_parens?: true,
    "Ash.Resource": [
      section_order: [
        :json_api,
        :postgres,
        :resource,
        :code_interface,
        :actions,
        :policies,
        :pub_sub,
        :preparations,
        :changes,
        :validations,
        :multitenancy,
        :attributes,
        :relationships,
        :calculations,
        :aggregates,
        :identities
      ]
    ],
    "Ash.Domain": [
      section_order: [:json_api, :resources, :policies, :authorization, :domain, :execution]
    ]
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  flux_vale: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

import_config "#{config_env()}.exs"
