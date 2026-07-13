defmodule FluxVale.MixProject do
  use Mix.Project

  def project do
    [
      app: :flux_vale,
      version: "0.1.0",
      elixir: "1.19.5",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      listeners: [Phoenix.CodeReloader],
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_add_apps: [
          :ex_unit
        ],
        plt_file: {:no_warn, "priv/plts/project.plt"},
        list_unused_filter: true
      ],
      consolidate_protocols: Mix.env() != :dev
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {FluxVale.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test,
        "coveralls.cobertura": :test,
        precommit: :test
      ]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:ash, "3.23.1"},
      {:ash_authentication, "4.13.7"},
      {:assent, "~> 0.2"},
      {:ash_json_api, "1.6.5"},
      {:ash_phoenix, "2.3.20"},
      {:ash_postgres, "2.8.0"},
      # NOTE: picosat_elixir is a native C dependency (requires make/elixir_make).
      # This is the SAT solver used by Ash.Policy.Authorizer for policy evaluation.
      # Ensure build tools are available in CI and deployment environments.
      {:picosat_elixir, "0.2.3"},
      {:bandit, "1.10.3"},
      {:credo, "1.7.14", only: [:dev, :test], runtime: false},
      {:dialyxir, "1.4.7", only: [:dev, :test], runtime: false},
      {:dns_cluster, "0.2.0"},
      {:ecto_sql, "3.13.5"},
      {:esbuild, "0.10.0", runtime: Mix.env() == :dev},
      {:excoveralls, "0.18.5", only: :test},
      {:gettext, "1.0.2"},
      {:heroicons,
       github: "tailwindlabs/heroicons", tag: "v2.2.0", sparse: "optimized", app: false, compile: false, depth: 1},
      {:jason, "1.4.4"},
      {:kubereq, "0.4.2"},
      {:lazy_html, "0.1.10", only: :test},
      {:mimic, "1.12.0", only: :test},
      {:oban, "~> 2.23"},
      {:ash_oban, "~> 0.8.10"},
      {:open_api_spex, "3.22.2"},
      {:phoenix, "1.8.4"},
      {:phoenix_ecto, "4.7.0"},
      {:phoenix_html, "4.3.0"},
      {:phoenix_live_dashboard, "0.8.7"},
      {:phoenix_live_reload, "1.6.2", only: :dev},
      {:phoenix_live_view, "1.1.25"},
      {:postgrex, "0.22.0"},
      {:req, "0.5.17"},
      {:sourceror, "1.12.0", only: [:dev, :test]},
      {:styler, "1.10.0", only: [:dev, :test], runtime: false},
      {:swoosh, "1.22.1"},
      {:tailwind, "0.4.1", runtime: Mix.env() == :dev},
      {:yaml_elixir, "~> 2.11"},
      {:telemetry_metrics, "1.1.0"},
      {:telemetry_poller, "1.3.0"}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["compile", "tailwind flux_vale", "esbuild flux_vale"],
      "assets.deploy": [
        "tailwind flux_vale --minify",
        "esbuild flux_vale --minify",
        "phx.digest"
      ],
      "db.setup": ["ash.setup", "ash.migrate", "run priv/repo/seeds.exs"],
      "db.reset": ["ash.tear_down", "db.setup"],
      lint: ["format", "credo"],
      "lint.ci": ["format --check-formatted", "credo"],
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        "lint.ci",
        "dialyzer",
        "test"
      ],
      setup: ["deps.get", "db.setup", "assets.setup", "assets.build"],
      test: ["db.setup --quiet", "test"]
    ]
  end
end
