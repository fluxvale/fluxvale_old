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
    extensions: [AshJsonApi.Resource],
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Dns
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Certificate
  alias FluxVale.Clients.K8s.Resources.Ingress
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Pod
  alias Kubereq.Kubeconfig

  json_api do
    type "domain"

    routes do
      base "/domains"

      index :read
      get :read
      post :create
      delete :destroy
      patch :verify, route: "/:id/verify"
    end
  end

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
    define :verify
    define :get_by_id, args: [:id]
    define :get_by_pod, args: [:pod_id]
  end

  actions do
    defaults [
      :read,
      # :status is intentionally NOT accepted here — it moves only via the
      # :verify action and the deferred verified->active reconciliation worker.
      # certificate_secret_name and status_message are internal-bookkeeping
      # fields updated alongside status transitions.
      update: [:certificate_secret_name, :status_message]
    ]

    # Custom destroy: cleans up per-domain K8s resources (IngressRoute +
    # Certificate CRD) before deleting the DB record. The cleanup is skipped
    # when the domain was never verified or the pod/namespace no longer exists.
    destroy :destroy do
      primary? true
      require_atomic? false

      change fn changeset, _context ->
        domain = changeset.data

        if domain_has_k8s_resources?(domain) do
          Ash.Changeset.before_action(changeset, fn cs ->
            case cleanup_k8s_resources(domain) do
              :ok ->
                cs

              {:error, error} ->
                Ash.Changeset.add_error(cs,
                  field: :name,
                  message: "K8s cleanup failed: #{error}"
                )
            end
          end)
        else
          changeset
        end
      end
    end

    create :create do
      accept [:name, :pod_id]
      change FluxVale.Infrastructure.Domain.SetUserFromActor
    end

    # Internal status-transition action used by :verify's after_action and the
    # deferred reconciliation worker. Validates the state machine.
    update :update_status do
      accept [:status, :certificate_secret_name, :status_message]
      require_atomic? false
      validate FluxVale.Infrastructure.Domain.StatusTransition
    end

    # User-facing verify action: checks DNS CNAME, creates cert + IngressRoute.
    # The action itself accepts no input — the status transition depends on
    # the DNS result, which is resolved in the after_action hook.
    update :verify do
      description "Checks the domain's DNS CNAME and requests a TLS certificate."
      accept []
      require_atomic? false

      change fn changeset, _context ->
        domain = changeset.data

        case check_name_not_live_elsewhere(domain) do
          :ok ->
            Ash.Changeset.after_action(changeset, fn _changeset, domain ->
              verify_domain(domain)
            end)

          {:error, message} ->
            Ash.Changeset.add_error(changeset, field: :name, message: message)
        end
      end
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

    validate FluxVale.Infrastructure.Domain.ValidatePodOwnership,
      on: :create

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

  @dialyzer {:nowarn_function, resolve_kubeconfig: 1}

  # --- Pre-flight uniqueness check ---

  # Rejects verification if another Domain with the same name is already
  # verified/active on a different pod. The partial unique index
  # domains_name_active_unique is the DB-level backstop for races.
  defp check_name_not_live_elsewhere(domain) do
    import Ash.Query

    conflict =
      __MODULE__
      |> filter(name == ^domain.name and status in [:verified, :active] and id != ^domain.id)
      |> Ash.read(authorize?: false)

    case conflict do
      {:ok, []} -> :ok
      {:ok, _existing} -> {:error, "is already verified or active on another pod"}
      # coveralls-ignore-next-line - defensive: DB error fails open, partial index backstops
      {:error, _error} -> :ok
    end
  end

  # --- Verify action core logic ---

  defp verify_domain(domain) do
    case Ash.load(domain, :pod, authorize?: false) do
      # coveralls-ignore-next-line - defensive: domain detached from pod
      {:ok, %{pod: nil} = domain} ->
        {:ok, domain}

      {:ok, %{pod: pod} = domain} ->
        with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
             {:ok, kubeconfig} <- resolve_kubeconfig(cluster) do
          do_verify(domain, pod, cluster, kubeconfig)
        else
          {:error, error} ->
            update_domain_status(domain, :error, nil, format_error(error))
        end

      # coveralls-ignore-next-line - defensive: Ash.load failure
      {:error, error} ->
        {:error, error}
    end
  end

  defp do_verify(domain, pod, cluster, kubeconfig) do
    ingress_host = cluster.ingress_host

    cond do
      is_nil(ingress_host) ->
        update_domain_status(
          domain,
          :error,
          nil,
          "Cluster has no ingress_host configured — cannot verify DNS"
        )

      Dns.resolves_to?(domain.name, ingress_host) ->
        create_k8s_resources(domain, pod, kubeconfig)

      true ->
        update_domain_status(
          domain,
          :pending,
          nil,
          "CNAME for #{domain.name} does not resolve to #{ingress_host}. " <>
            "Point your domain's CNAME/A record at #{ingress_host} and try again."
        )
    end
  end

  defp create_k8s_resources(domain, pod, kubeconfig) do
    sanitized = sanitize_domain_name(domain.name)
    secret_name = "#{sanitized}-tls"
    resource_name = "app-ingress-#{sanitized}"

    with {:ok, _cert} <-
           Certificate.create(kubeconfig, pod.namespace, sanitized, %{
             domain: domain.name,
             secret_name: secret_name,
             issuer: "letsencrypt-production-http01"
           }),
         {:ok, _ingress} <-
           Ingress.create(kubeconfig, pod.namespace, resource_name, %{
             host: domain.name,
             service_name: "app",
             service_port: 80,
             tls: true,
             tls_secret_name: secret_name
           }) do
      update_domain_status(domain, :verified, secret_name, nil)
    else
      {:error, error} ->
        update_domain_status(
          domain,
          :error,
          nil,
          "K8s resource creation failed: #{format_error(error)}"
        )
    end
  end

  # Converts a domain name to a K8s-safe resource/label segment.
  # "myapp.example.com" -> "myapp-example-com"
  defp sanitize_domain_name(name) do
    String.replace(name, ".", "-")
  end

  # --- Kubeconfig resolution (duplicated from Pod — extract to shared module if a third consumer appears) ---

  defp resolve_kubeconfig(cluster) do
    case cluster.kubeconfig_path do
      nil ->
        Client.kubeconfig()

      path ->
        # coveralls-ignore-start - defensive: file-based kubeconfig, same pattern as Pod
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
        else
          {:error, "kubeconfig file not found: #{path}"}
        end

        # coveralls-ignore-stop
    end
  end

  # --- Status update helper ---

  defp update_domain_status(domain, status, cert_secret, message) do
    domain
    |> Ash.Changeset.for_update(
      :update_status,
      %{
        status: status,
        certificate_secret_name: cert_secret,
        status_message: message
      },
      authorize?: false
    )
    |> Ash.update()
  end

  # --- Destroy K8s cleanup ---

  defp domain_has_k8s_resources?(%{status: status, certificate_secret_name: cert_secret}) do
    status in [:verified, :active] and not is_nil(cert_secret)
  end

  defp cleanup_k8s_resources(domain) do
    case Ash.load(domain, :pod, authorize?: false) do
      # coveralls-ignore-next-line - defensive: domain detached from pod
      {:ok, %{pod: nil}} ->
        :ok

      {:ok, %{pod: pod}} when is_nil(pod.namespace) ->
        :ok

      {:ok, %{pod: pod}} ->
        sanitized = sanitize_domain_name(domain.name)

        with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
             {:ok, kubeconfig} <- resolve_kubeconfig(cluster),
             {:ok, _ingress} <-
               safe_delete(Ingress, kubeconfig, pod.namespace, "app-ingress-#{sanitized}"),
             {:ok, _cert} <- safe_delete(Certificate, kubeconfig, pod.namespace, sanitized) do
          :ok
        else
          {:error, error} -> {:error, format_error(error)}
        end

      # coveralls-ignore-next-line - defensive: Ash.load failure
      {:error, error} ->
        {:error, format_error(error)}
    end
  end

  defp safe_delete(module, kubeconfig, namespace, name) do
    case module.delete(kubeconfig, namespace, name) do
      :ok -> {:ok, nil}
      {:error, %Error{reason: :not_found}} -> {:ok, nil}
      {:error, _error} = error -> error
    end
  end

  defp format_error(%Error{message: message}), do: message
  # coveralls-ignore-next-line - defensive: callers pass Error structs, not bare strings
  defp format_error(message) when is_binary(message), do: message

  # coveralls-ignore-next-line - defensive: all callers pass Error structs or strings
  defp format_error(error), do: inspect(error)
end
