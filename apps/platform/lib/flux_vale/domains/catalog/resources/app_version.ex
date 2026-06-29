defmodule FluxVale.Catalog.AppVersion do
  @moduledoc """
  AppVersion resource — a concrete deployable version of an App.

  Carries the deploy blueprint (image, port, default env vars, and resource
  defaults) that a one-click deploy copies onto a new Infrastructure.Pod.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Catalog,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  json_api do
    type "app_version"

    routes do
      base "/app-versions"

      get :read
      index :read
    end

    includes [
      :app
    ]
  end

  postgres do
    table "app_versions"
    repo FluxVale.Repo
  end

  code_interface do
    domain FluxVale.Catalog
    define :create
    define :read
    define :update
    define :destroy
    define :get_by_id, args: [:id]
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :version,
        :image,
        :port,
        :default_env_vars,
        :configurable_env_vars,
        :default_cpu_cores,
        :default_memory_mb,
        :default_storage_gb,
        :release_notes,
        :published_at,
        :app_id
      ],
      update: [
        :version,
        :image,
        :port,
        :default_env_vars,
        :configurable_env_vars,
        :default_cpu_cores,
        :default_memory_mb,
        :default_storage_gb,
        :release_notes,
        :published_at
      ]
    ]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end
  end

  policies do
    policy always() do
      authorize_if actor_present()
    end
  end

  validations do
    validate compare(:port, greater_than_or_equal_to: 1, less_than_or_equal_to: 65_535),
      on: [:create, :update],
      message: "must be a valid port number (1-65535)"
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :version, :string do
      allow_nil? false
      public? true
    end

    attribute :image, :string do
      allow_nil? false
      public? true
    end

    attribute :port, :integer do
      allow_nil? false
      public? true
    end

    attribute :default_env_vars, :map do
      allow_nil? false
      default %{}
      public? true
    end

    attribute :configurable_env_vars, :map do
      allow_nil? false
      default %{}
      public? true
    end

    attribute :default_cpu_cores, :decimal do
      allow_nil? false
      default 0.5
      public? true
    end

    attribute :default_memory_mb, :integer do
      allow_nil? false
      default 256
      public? true
    end

    attribute :default_storage_gb, :integer do
      allow_nil? false
      default 0
      public? true
    end

    attribute :release_notes, :string do
      allow_nil? true
      public? true
    end

    attribute :published_at, :utc_datetime_usec do
      allow_nil? true
      public? true
    end

    create_timestamp :inserted_at do
      public? true
    end

    update_timestamp :updated_at do
      public? true
    end
  end

  relationships do
    belongs_to :app, FluxVale.Catalog.App do
      allow_nil? false
      public? true
    end
  end

  identities do
    identity :unique_version_per_app, [:version, :app_id]
  end
end
