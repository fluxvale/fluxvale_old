import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/flux_vale start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :flux_vale, FluxValeWeb.Endpoint, server: true
end

config :flux_vale, FluxValeWeb.Endpoint, http: [port: String.to_integer(System.get_env("PORT", "4000"))]

if config_env() == :prod do
  database_url =
    FluxVale.Secrets.get("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want to
  # check this value into version control, so we use an environment variable instead.
  secret_key_base =
    FluxVale.Secrets.get("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"

  # Session cookie domain — derived from PHX_HOST so the cookie is shared
  # across www and bare domain (e.g., www.fluxvale.com → fluxvale.com).
  # This prevents Cloudflare canonical redirects from dropping the session.
  session_domain = String.replace_prefix(host, "www.", "")

  # ## Configuring the mailer
  #
  # In production we use Postmark via Swoosh. The API key and sender address
  # are loaded from Bitwarden Secrets Manager via fnox (FluxVale.Secrets).
  # The API client (Req) is set at compile-time in config/prod.exs:
  #
  #     config :swoosh, :api_client, Swoosh.ApiClient.Req
  #
  # See https://hexdocs.pm/swoosh/Swoosh.html#module-installation for details.
  postmark_api_key =
    FluxVale.Secrets.get("POSTMARK_API_KEY") ||
      raise """
      environment variable POSTMARK_API_KEY is missing.
      Ensure it is defined in Bitwarden Secrets Manager and accessible via fnox.
      """

  postmark_sender_email =
    FluxVale.Secrets.get("POSTMARK_SENDER_EMAIL") || "support@fluxvale.com"

  log_level = if System.get_env("ECTO_DEBUG") == "true", do: :debug, else: :info

  # Usage metering rates (credits per unit-hour; 1 credit = 1 USD cent).
  # Each rate is independently overridable via env; unset values fall back to
  # the config.exs defaults (read here so the defaults aren't duplicated).
  # See fluxvale-bzf.4.
  base_rates = Application.get_env(:flux_vale, :usage_rates, [])

  rates =
    for {dim, env_var} <- [
          cpu: "USAGE_RATE_CPU",
          ram: "USAGE_RATE_RAM",
          storage: "USAGE_RATE_STORAGE"
        ] do
      value =
        case System.get_env(env_var) do
          # Pass strings through; Decimal.new/1 in operations.ex handles parsing.
          nil -> base_rates[dim]
          raw -> raw
        end

      {dim, value}
    end

  # Dodo Payments secrets (fluxvale-bzf.3). Resolved via FluxVale.Secrets
  # (fnox in prod, env vars in dev/test). The Billing.Dodo client and the
  # webhook verifier read these directly via FluxVale.Secrets.get/1 rather
  # than app env, so we don't need to duplicate them here as `config` entries.
  # Override the base URL + return URL via env if different from config.exs
  # defaults (e.g. switch DODO_API_BASE_URL to https://api.dodopayments.com at
  # go-live, set DODO_RETURN_URL to the production web URL).
  dodo_api_base_url_env = System.get_env("DODO_API_BASE_URL")

  if dodo_api_base_url_env do
    config :flux_vale, dodo_api_base_url: dodo_api_base_url_env
  end

  dodo_return_url_env = System.get_env("DODO_RETURN_URL")

  if dodo_return_url_env do
    config :flux_vale, dodo_return_url: dodo_return_url_env
  end

  config :flux_vale, FluxVale.Mailer,
    adapter: Swoosh.Adapters.Postmark,
    api_key: postmark_api_key

  config :flux_vale, FluxVale.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6,
    log: log_level

  config :flux_vale, FluxValeWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base

  config :flux_vale, :authentik,
    client_id: System.get_env("AUTHENTIK_CLIENT_ID") || raise("AUTHENTIK_CLIENT_ID is missing"),
    client_secret: System.get_env("AUTHENTIK_CLIENT_SECRET") || raise("AUTHENTIK_CLIENT_SECRET is missing"),
    base_url: System.get_env("AUTHENTIK_BASE_URL", "https://id.fluxvale.com"),
    redirect_uri: System.get_env("AUTHENTIK_REDIRECT_URI", "https://#{host}/auth")

  config :flux_vale, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  # Kubernetes configuration for production
  # Supports file-based kubeconfig or base64-encoded kubeconfig from env var
  # Set K8S_ENABLED=false to disable K8s client entirely
  config :flux_vale, :k8s,
    enabled: System.get_env("K8S_ENABLED", "true") == "true",
    kubeconfig_path: System.get_env("KUBECONFIG_PATH"),
    kubeconfig_base64: System.get_env("KUBECONFIG_BASE64")

  config :flux_vale, :postmark_sender_email, postmark_sender_email
  config :flux_vale, :session_domain, session_domain

  # SFTPGo gateway — admin password from env (set via fnox on the cluster).
  # gateway_host is the public SFTP endpoint; *.fluxvale.app is Cloudflare-
  # proxied (HTTP-only), so SFTP uses a DNS-only host or direct IP (vfz.8).
  config :flux_vale, :sftp_go,
    base_url: System.get_env("SFTPGO_BASE_URL", "http://sftpgo-gateway.platform.svc:8080"),
    admin_username: System.get_env("SFTPGO_ADMIN_USER", "admin"),
    admin_password: System.get_env("SFTPGO_ADMIN_PASSWORD", "admin"),
    gateway_host: System.get_env("SFTPGO_GATEWAY_HOST", "sftp.fluxvale.app")

  config :flux_vale, :usage_rates, rates

  # Base URL for frontend redirects (OIDC callbacks, etc.).
  # Derived from PHX_HOST so links always point to the correct domain.
  config :flux_vale, :web_url, "https://#{host}"

  config :flux_vale,
         :welcome_credit_amount,
         String.to_integer(System.get_env("WELCOME_CREDIT_AMOUNT", "300"))

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :flux_vale, FluxValeWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :flux_vale, FluxValeWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.
end
