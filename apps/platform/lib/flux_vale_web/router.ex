defmodule FluxValeWeb.Router do
  use FluxValeWeb, :router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {FluxValeWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  pipeline :api do
    plug(:accepts, ["json", "json-api"])
    plug(:fetch_session)
    plug(FluxValeWeb.Plugs.Authenticate)
    plug(FluxValeWeb.Plugs.SetAshActor)
  end

  scope "/api/json" do
    pipe_through([:api])

    forward("/swaggerui", OpenApiSpex.Plug.SwaggerUI,
      path: "/api/json/open_api",
      default_model_expand_depth: 4
    )

    forward("/", FluxValeWeb.AshJsonApiRouter)
  end

  scope "/", FluxValeWeb do
    pipe_through(:browser)

    live_session :public, layout: {FluxValeWeb.Layouts, :public} do
      live("/", HomeLive, :index)
    end
  end

  # Public health check — no auth required (used by K8s probes)
  scope "/api", FluxValeWeb do
    get("/health", HealthController, :check)
  end

  scope "/api", FluxValeWeb do
    pipe_through(:api)

    get("/me", AuthController, :me)
    post("/auth/logout", AuthController, :logout)
    post("/billing/buy-credits", BillingController, :buy_credits)
  end

  # Third-party webhooks — unauthenticated (callers are external services;
  # auth is via per-provider signature verification in the controller, not the
  # FluxVale session). Uses a minimal pipeline so the Authenticate plug
  # doesn't reject them. Add new webhooks under this scope as new controllers.
  scope "/api/webhooks", FluxValeWeb do
    pipe_through([:fetch_session])

    post("/dodo", DodoWebhookController, :webhook)
  end

  scope "/auth" do
    pipe_through(:browser)

    forward("/", FluxValeWeb.AuthPlug)
  end

  # Dev-only auth bypass — uses minimal pipeline (fetch_session only) to avoid
  # the :api pipeline's Authenticate plug, which would reject unauthenticated requests
  if Application.compile_env(:flux_vale, :dev_routes) do
    scope "/api", FluxValeWeb do
      pipe_through([:fetch_session])
      post("/auth/dev-login", AuthController, :dev_login)
    end
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:flux_vale, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through(:browser)

      live_dashboard("/dashboard", metrics: FluxValeWeb.Telemetry)
      forward("/mailbox", Plug.Swoosh.MailboxPreview)
    end
  end
end
