defmodule FluxVale.Catalog.App do
  @moduledoc """
  App resource — the canonical catalog entry a user browses (e.g. \"Forgejo\").

  Groups one or more AppVersions. A specific AppVersion provides the deploy
  blueprint (image, port, env vars, resource defaults) that seeds a Pod.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Catalog,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  json_api do
    type "app"

    routes do
      base "/apps"

      get :read
      index :read
    end

    includes [
      :category,
      :app_versions
    ]
  end

  postgres do
    table "apps"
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
      create: [
        :name,
        :slug,
        :tagline,
        :description,
        :icon_url,
        :source_url,
        :docs_url,
        :category_id
      ],
      update: [
        :name,
        :tagline,
        :description,
        :icon_url,
        :source_url,
        :docs_url,
        :category_id
      ]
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

    attribute :tagline, :string do
      allow_nil? true
      constraints max_length: 140
      public? true
    end

    attribute :description, :string do
      allow_nil? true
      public? true
    end

    attribute :icon_url, :string do
      allow_nil? true
      public? true
    end

    attribute :source_url, :string do
      allow_nil? true
      public? true
    end

    attribute :docs_url, :string do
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
    belongs_to :category, FluxVale.Catalog.Category do
      allow_nil? false
      public? true
    end

    has_many :app_versions, FluxVale.Catalog.AppVersion do
      public? true
    end
  end

  identities do
    identity :unique_slug, [:slug]
    identity :unique_name, [:name]
  end
end
