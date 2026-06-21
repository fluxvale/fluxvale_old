defmodule FluxVale.Catalog.Category do
  @moduledoc """
  Category resource for grouping catalog apps (e.g. Databases, Developer Tools).
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Catalog,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  json_api do
    type "category"

    routes do
      base "/categories"

      get :read
      index :read
    end

    includes [
      :apps
    ]
  end

  postgres do
    table "categories"
    repo FluxVale.Repo
  end

  code_interface do
    domain FluxVale.Catalog
    define :create
    define :read
    define :update
    define :destroy
    define :get_by_id, args: [:id]
    define :get_by_slug, args: [:slug]
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [:name, :slug, :description, :icon],
      update: [:name, :description, :icon]
    ]

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    read :get_by_slug do
      argument :slug, :string, allow_nil?: false
      get? true
      filter expr(slug == ^arg(:slug))
    end
  end

  policies do
    policy always() do
      authorize_if actor_present()
    end
  end

  validations do
    validate match(:slug, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/),
      on: :create,
      message: "must contain only lowercase alphanumeric characters and hyphens"
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :slug, :string do
      allow_nil? false
      public? true
    end

    attribute :description, :string do
      allow_nil? true
      public? true
    end

    attribute :icon, :string do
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
    has_many :apps, FluxVale.Catalog.App do
      public? true
    end
  end

  identities do
    identity :unique_slug, [:slug]
    identity :unique_name, [:name]
  end
end
