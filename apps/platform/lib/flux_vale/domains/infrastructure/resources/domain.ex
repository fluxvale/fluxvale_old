defmodule FluxVale.Infrastructure.Domain do
  @moduledoc """
  Custom domain resource for routing a user's own domain at a pod with TLS.

  A `Domain` belongs to a `Pod` and moves through a verification/issuance
  lifecycle (`pending → verified → active`, with `error` from any state) before
  it is served. The K8s side effects (per-domain IngressRoute + cert-manager
  `Certificate`) are wired in the integration PR; this resource defines the data
  model, ownership policies, and the one-domain-per-pod MVP limit.

  ## MVP Limit

  At most **one** custom domain per pod, enforced by the `unique_domain_per_pod`
  identity.
  """

  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Infrastructure,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Pod

  postgres do
    table "domains"
    repo FluxVale.Repo

    # Ownership queries (relates_to_actor_via(:user)) and FK cleanup filter on
    # user_id; index it explicitly since there is no identity on this column.
    custom_indexes do
      index [:user_id]
    end
  end

  code_interface do
    domain FluxVale.Infrastructure
    define :create
    define :read
    define :update
    define :destroy
    define :get_by_id, args: [:id]
    define :get_by_pod, args: [:pod_id]
  end

  actions do
    defaults [
      :read,
      :destroy,
      # :status is intentionally NOT accepted here — it moves only via the
      # :verify action (fluxvale-i2q.4 PR 2 Step 3) and the deferred
      # verified->active reconciliation worker. certificate_secret_name and
      # status_message are internal-bookkeeping fields updated alongside
      # status transitions.
      update: [:certificate_secret_name, :status_message]
    ]

    create :create do
      accept [:name, :pod_id]
      change FluxVale.Infrastructure.Domain.SetUserFromActor
    end

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    read :get_by_pod do
      argument :pod_id, :uuid, allow_nil?: false
      filter expr(pod_id == ^arg(:pod_id))
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via(:user)
    end

    policy action_type(:create) do
      authorize_if actor_present()
    end

    policy action_type(:update) do
      authorize_if relates_to_actor_via(:user)
    end

    policy action_type(:destroy) do
      authorize_if relates_to_actor_via(:user)
    end
  end

  validations do
    validate present(:pod_id),
      on: :create,
      message: "is required"

    validate present(:user_id),
      on: :create,
      message: "is required"

    validate match(:name, ~r/^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$/),
      on: :create,
      message: "must be a valid domain (lowercase letters, digits, dots, and hyphens)"

    # RFC 1035 caps DNS names at 253 characters; also keeps PR 2's K8s label
    # derivation within sane bounds.
    validate string_length(:name, max: 253),
      on: :create,
      message: "must be 253 characters or fewer"

    validate string_length(:status_message, max: 500),
      where: [present(:status_message)]
  end

  attributes do
    uuid_primary_key :id do
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :status, FluxVale.Infrastructure.Domain.Status do
      allow_nil? false
      default :pending
      public? true
    end

    attribute :certificate_secret_name, :string do
      allow_nil? true
      public? true
    end

    attribute :status_message, :string do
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
    belongs_to :pod, Pod do
      allow_nil? true
      public? true
    end

    belongs_to :user, User do
      allow_nil? true
      public? true
    end
  end

  identities do
    # Same domain name can't be attached to the same pod twice.
    identity :unique_name_per_pod, [:name, :pod_id]

    # MVP limit: at most one custom domain per pod.
    identity :unique_domain_per_pod, [:pod_id]
  end
end
