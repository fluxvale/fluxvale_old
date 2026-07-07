defmodule FluxVale.Infrastructure.Cluster do
  @moduledoc """
  Cluster resource for Kubernetes cluster management.

  Represents a K8s cluster that FluxVale can deploy customer workloads to.
  Stores cluster metadata and cached health/capacity data from periodic checks.
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Infrastructure,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Resources.Node
  alias Kubereq.Kubeconfig

  json_api do
    type "cluster"

    routes do
      base "/clusters"

      get :read
      index :read
    end
  end

  postgres do
    table "clusters"
    repo FluxVale.Repo
  end

  code_interface do
    domain FluxVale.Infrastructure
    define :create
    define :read
    define :update
    define :destroy
    define :get_by_id, args: [:id]
    define :get_by_slug, args: [:slug]
    define :perform_health_check, args: [:cluster_id]
    define :update_status
  end

  actions do
    defaults [
      :read,
      :destroy,
      create: [
        :name,
        :slug,
        :provider,
        :region,
        :api_endpoint,
        :kubeconfig_path,
        :environment,
        :domain,
        :ingress_host
      ],
      update: [
        :name,
        :region,
        :api_endpoint,
        :kubeconfig_path,
        :environment,
        :domain,
        :ingress_host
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

    update :update_status do
      accept [:status, :status_message, :capacity_cpu, :capacity_memory, :last_checked_at]
    end

    action :perform_health_check, :struct do
      description """
      Queries the cluster's K8s API for node capacity and updates the record.

      This is a state-mutating action — it writes to status, capacity_cpu,
      capacity_memory, status_message, and last_checked_at.
      """

      argument :cluster_id, :uuid, allow_nil?: false
      constraints instance_of: __MODULE__

      run fn input, _context ->
        # Use authorize?: false since this is an internal lookup by ID
        case get_by_id(input.arguments.cluster_id, authorize?: false) do
          {:ok, cluster} ->
            now = DateTime.utc_now()

            result =
              case resolve_kubeconfig(cluster) do
                {:ok, kubeconfig} ->
                  case Node.capacity(kubeconfig) do
                    {:ok, %{cpu: cpu, memory: memory}} ->
                      Ash.Changeset.for_update(cluster, :update_status, %{
                        status: :active,
                        status_message: nil,
                        capacity_cpu: cpu,
                        capacity_memory: memory,
                        last_checked_at: now
                      })

                    {:error, error} ->
                      Ash.Changeset.for_update(cluster, :update_status, %{
                        status: :offline,
                        status_message: format_error(error),
                        last_checked_at: now
                      })
                  end

                {:error, error} ->
                  Ash.Changeset.for_update(cluster, :update_status, %{
                    status: :offline,
                    status_message: truncate("kubeconfig resolution failed: #{inspect(error)}"),
                    last_checked_at: now
                  })
              end

            case Ash.update(result, authorize?: false) do
              {:ok, updated} -> {:ok, updated}
              {:error, error} -> {:error, Ash.Error.to_error_class(error)}
            end

          {:error, _reason} = error ->
            error
        end
      end
    end
  end

  policies do
    # All actions require authentication - only authenticated users can access clusters
    # This covers both read (listing clusters for create pod form) and other actions
    policy always() do
      authorize_if actor_present()
    end
  end

  validations do
    validate match(:slug, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/),
      on: :create,
      message: "must contain only lowercase alphanumeric characters and hyphens"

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

    attribute :slug, :string do
      allow_nil? false
      public? true
    end

    attribute :provider, FluxVale.Infrastructure.Cluster.Provider do
      allow_nil? false
      public? true
    end

    attribute :region, :string do
      allow_nil? false
      default "local"
      public? true
    end

    attribute :api_endpoint, :string do
      allow_nil? false
      public? true
    end

    attribute :kubeconfig_path, :string do
      allow_nil? true
      public? true
    end

    attribute :status, FluxVale.Infrastructure.Cluster.Status do
      allow_nil? false
      default :active
      public? true
    end

    attribute :status_message, :string do
      allow_nil? true
      constraints max_length: 500
      public? true
    end

    attribute :last_checked_at, :utc_datetime_usec do
      allow_nil? true
      public? true
    end

    attribute :capacity_cpu, :decimal do
      allow_nil? true
      public? true
    end

    attribute :capacity_memory, :integer do
      allow_nil? true
      public? true
    end

    attribute :environment, FluxVale.Infrastructure.Cluster.Environment do
      allow_nil? false
      public? true
    end

    attribute :domain, :string do
      allow_nil? true
      public? true
    end

    # The cluster's ingress IP or canonical hostname (e.g. "203.0.113.10" or
    # "eu-ingress.fluxvale.app") that user custom-domain CNAME/A records must
    # resolve to. Used by Domain :verify (fluxvale-i2q.4 PR 2) as the expected
    # target for Dns.resolves_to?/2. Per-cluster, mirroring :domain and
    # :kubeconfig_path — clusters in different regions have different ingresses.
    attribute :ingress_host, :string do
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

  identities do
    identity :unique_slug, [:slug]
    identity :unique_name, [:name]
  end

  @dialyzer [
    {:nowarn_function, resolve_kubeconfig: 1},
    {:nowarn_function, format_error: 1}
  ]

  defp resolve_kubeconfig(cluster) do
    case cluster.kubeconfig_path do
      nil ->
        Client.kubeconfig()

      path ->
        if File.exists?(path) do
          # coveralls-ignore-start - defensive: unreadable file after exists? check
          try do
            kubeconfig =
              Kubeconfig.load([
                {Kubeconfig.File, path: path},
                Kubeconfig.CurrentContext
              ])

            if is_nil(kubeconfig.current_context) or kubeconfig.clusters == [] do
              {:error, "invalid kubeconfig: no current context or clusters in #{path}"}
            else
              {:ok, kubeconfig}
            end
          rescue
            e -> {:error, Exception.message(e)}
          end

          # coveralls-ignore-stop
        else
          {:error, "kubeconfig file not found: #{path}"}
        end
    end
  end

  defp format_error(%FluxVale.Clients.K8s.Error{reason: reason, message: message}) do
    truncate("#{reason}: #{message}")
  end

  defp format_error(error), do: truncate(inspect(error))

  defp truncate(msg) when is_binary(msg) do
    if String.length(msg) > 500, do: String.slice(msg, 0, 497) <> "...", else: msg
  end
end
