defmodule FluxVale.Infrastructure.Pod do
  @moduledoc """
  Pod resource for Kubernetes workload management.

  Represents a user's running application — it maps to an entire K8s namespace
  containing a Deployment, Service, IngressRoute, optional PVC, and optional Secret.

  The Pod resource manages:
  - Data model: pod configuration (image, resources, env vars, subdomain)
  - State machine: pending → deploying → running ⇄ stopped, with error from any state
  - K8s orchestration: deploy creates all K8s resources; destroy tears them down

  ## Background Deploy

  The `deploy` action transitions the pod to `:deploying` and enqueues a background
  AshOban job (`:deploy` trigger) that performs the K8s orchestration. The action
  returns immediately with `:deploying`; the background job transitions the pod to
  `:starting` on success (K8s resources applied, awaiting readiness) or `:error` on
  failure. The status reconciler (`:reconcile_status` trigger, fluxvale-ozu.4) then
  promotes `:starting` → `:running` once the Deployment's readyReplicas match. Clients
  should poll the pod status to observe the final result.

  ## JSON:API Lifecycle Endpoints

  The lifecycle actions (deploy, stop, start, destroy_k8s) are implemented as update
  actions and exposed via PATCH endpoints. This is intentional — they modify pod state
  and are semantically updates, even though they trigger side effects in Kubernetes.

  ## Known Limitations

  ### Stale Response Data
  The `deploy` action returns the pod in `:deploying` state (not the post-K8s state).
  `stop`/`start`/`destroy_k8s` still perform K8s calls synchronously in `after_action`
  hooks; their HTTP response reflects the pod state after the DB commit, not the
  post-operation state. Clients should poll the pod status after receiving a 200 to see
  the actual result of K8s operations. `start` lands the pod in `:starting` and the
  reconciler promotes it to `:running` once replicas are ready.

  ### Partial K8s Deployments
  The deploy action creates multiple K8s resources in sequence (namespace → PVC →
  secret → deployment → service → ingress). If the background job encounters a K8s
  error, it immediately transitions the pod to `:error` with a descriptive
  `status_message`. The AshOban `on_error` handler (`mark_deploy_error`) is a
  backstop for unexpected crashes (process killed, DB write failure) that bypass
  the normal error path. A stuck `:deploying` pod (process killed before any
  handler runs) is swept by the status reconciler's `deployed_at` staleness timeout
  (fluxvale-ozu.4).
  """
  use Ash.Resource,
    otp_app: :flux_vale,
    domain: FluxVale.Infrastructure,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshJsonApi.Resource, AshOban],
    authorizers: [Ash.Policy.Authorizer]

  alias FluxVale.Catalog.AppVersion
  alias FluxVale.Clients.K8s.Client
  alias FluxVale.Clients.K8s.Error
  alias FluxVale.Clients.K8s.Resources.Certificate
  alias FluxVale.Clients.K8s.Resources.Deployment
  alias FluxVale.Clients.K8s.Resources.Ingress
  alias FluxVale.Clients.K8s.Resources.Namespace
  alias FluxVale.Clients.K8s.Resources.PersistentVolumeClaim
  alias FluxVale.Clients.K8s.Resources.Secret
  alias FluxVale.Clients.K8s.Resources.Service
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Domain
  alias FluxVale.Infrastructure.SftpCredentialOperations
  alias Kubereq.Kubeconfig

  require Logger

  json_api do
    type "pod"

    routes do
      base "/pods"

      get :read
      index :read
      post :create
      patch :update, route: "/:id"
      delete :delete, route: "/:id"

      patch :deploy, route: "/:id/deploy"
      patch :stop, route: "/:id/stop"
      patch :start, route: "/:id/start"
      patch :destroy_k8s, route: "/:id/destroy-k8s"
    end

    includes [
      :cluster,
      :app_version
    ]
  end

  postgres do
    table "pods"
    repo FluxVale.Repo
  end

  oban do
    triggers do
      trigger :deploy do
        action :perform_deploy
        queue :deployments
        scheduler_cron false
        on_error :mark_deploy_error
        worker_module_name __MODULE__.Deploy.Worker
        scheduler_module_name __MODULE__.Deploy.Scheduler
      end

      trigger :reconcile_status do
        action :perform_reconcile
        queue :reconciler
        scheduler_cron "* * * * *"
        where expr(status in [:deploying, :starting, :running])
        worker_module_name __MODULE__.Reconcile.Worker
        scheduler_module_name __MODULE__.Reconcile.Scheduler
      end

      trigger :settle_usage do
        action :settle_usage
        queue :metering
        scheduler_cron "*/15 * * * *"
        # Fires for running pods (CPU/RAM + storage via running_since) AND
        # stopped/error pods (storage-only via storage_metering_since — the PVC
        # persists and keeps accruing cost while the pod is not serving traffic).
        # See fluxvale-06h.
        where expr(
                status in [:running, :stopped, :error] and
                  (not is_nil(running_since) or not is_nil(storage_metering_since))
              )

        worker_module_name __MODULE__.SettleUsage.Worker
        scheduler_module_name __MODULE__.SettleUsage.Scheduler
      end

      trigger :teardown do
        action :perform_teardown
        queue :deployments
        scheduler_cron false
        on_error :mark_teardown_error
        worker_module_name __MODULE__.Teardown.Worker
        scheduler_module_name __MODULE__.Teardown.Scheduler
      end
    end
  end

  code_interface do
    domain FluxVale.Infrastructure
    define :create
    define :read
    define :update
    define :update_status
    define :destroy
    define :delete, args: [:id]
    define :get_by_id, args: [:id]
    define :get_by_slug_and_cluster, args: [:slug, :cluster_id]
    define :deploy
    define :stop
    define :start
    define :destroy_k8s
    define :perform_reconcile
    define :perform_teardown
    define :mark_teardown_error
  end

  actions do
    defaults [
      :read
    ]

    create :create do
      accept [
        :name,
        :cluster_id,
        :image,
        :port,
        :cpu_cores,
        :memory_mb,
        :storage_gb,
        :sftp_enabled,
        :env_vars,
        :app_version_id
      ]

      argument :region, :string, allow_nil?: true, public?: true

      change FluxVale.Infrastructure.Pod.SetUserFromActor
      change FluxVale.Infrastructure.Pod.ResolveClusterFromRegion
      change FluxVale.Infrastructure.Pod.DeriveFromAppVersion
      change FluxVale.Infrastructure.Pod.GenerateSlugAndSubdomain
    end

    # require_atomic? false is needed because env_vars uses EnvVarValues validation
    # which is non-atomic (atomic? false). Non-atomic validations propagate to all
    # actions they run on, requiring atomic: false on those actions.
    update :update do
      accept [:name, :env_vars]
      require_atomic? false
    end

    update :update_status do
      accept [:status, :namespace, :status_message]
      require_atomic? false

      change FluxVale.Infrastructure.Pod.SetRunningSince

      validate FluxVale.Infrastructure.Pod.StatusTransition
    end

    destroy :destroy do
      primary? true
      require_atomic? false
    end

    action :delete, :struct do
      description """
      Deletes a pod (HTTP DELETE /pods/:id). Never-deployed pods (no namespace)
      are hard-deleted synchronously. Deployed pods flip to :deleting and enqueue
      an AshOban :teardown trigger that tears down K8s resources in the background
      and hard-deletes the row on success (retries transient K8s failures; the
      trigger's on_error flips to :error once retries are exhausted). Ownership is
      enforced by the authorized get_by_id read below. (fluxvale-h0l)
      """

      argument :id, :uuid, allow_nil?: false, public?: true
      constraints instance_of: __MODULE__

      run fn input, %{actor: actor} ->
        case get_by_id(input.arguments.id, actor: actor) do
          {:ok, pod} ->
            cond do
              pod.status == :deleting ->
                # Already mid-teardown — don't enqueue a duplicate :teardown job.
                {:ok, pod}

              pod.namespace ->
                with {:ok, deleting_pod} <-
                       update_pod_status(
                         pod,
                         :deleting,
                         pod.namespace,
                         "Tearing down K8s resources..."
                       ) do
                  AshOban.run_trigger(deleting_pod, :teardown)
                  {:ok, deleting_pod}
                end

              true ->
                # Never deployed (no namespace) — hard-delete synchronously.
                case Ash.destroy(pod, authorize?: false) do
                  :ok -> {:ok, pod}
                  # coveralls-ignore-next-line - defensive: no FK dependents.
                  {:error, _reason} = error -> error
                end
            end

          {:error, _reason} = error ->
            error
        end
      end
    end

    read :get_by_id do
      argument :id, :uuid, allow_nil?: false
      get? true
      filter expr(id == ^arg(:id))
    end

    read :get_by_slug_and_cluster do
      argument :slug, :string, allow_nil?: false
      argument :cluster_id, :uuid, allow_nil?: false
      get? true
      filter expr(slug == ^arg(:slug) and cluster_id == ^arg(:cluster_id))
    end

    update :deploy do
      description "Enqueues a background deploy job and transitions the pod to :deploying."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.status in [:pending, :error] do
          ns = "app-#{String.slice(to_string(pod.id), 0, 8)}"

          changeset
          |> Ash.Changeset.force_change_attribute(:status, :deploying)
          |> Ash.Changeset.force_change_attribute(:namespace, ns)
          |> Ash.Changeset.force_change_attribute(:status_message, "Deploying to Kubernetes...")
          |> Ash.Changeset.force_change_attribute(:deployed_at, DateTime.utc_now())
        else
          Ash.Changeset.add_error(
            changeset,
            "cannot deploy pod in #{pod.status} state (must be pending or error)"
          )
        end
      end

      change {AshOban.Changes.RunObanTrigger, trigger: :deploy}
    end

    update :perform_deploy do
      description "Performs the K8s deployment orchestration. Run by the AshOban deploy trigger."
      require_atomic? false
      accept []

      change FluxVale.Infrastructure.Pod.PerformDeploy
    end

    update :perform_teardown do
      description """
      Tears down K8s resources and hard-deletes the pod row on success.
      Run by the AshOban teardown trigger (one-shot). Returns an error on K8s
      failure so Oban retries transient cluster outages; the trigger's on_error
      handler (:mark_teardown_error) flips the pod to :error once retries exhaust.
      """

      require_atomic? false
      accept []

      change FluxVale.Infrastructure.Pod.PerformTeardown
    end

    update :perform_reconcile do
      description """
      Reconciles pod status against real K8s Deployment state.
      Run by the AshOban reconcile_status trigger (scheduled every minute).
      Promotes :starting → :running once readyReplicas match, demotes to :error
      on crash-loop / failed rollout, and time-outs stuck :deploying pods.
      """

      require_atomic? false
      accept []

      change FluxVale.Infrastructure.Pod.ReconcileStatus
    end

    update :settle_usage do
      description """
      Settles usage accrued since :running_since against the owning org's wallet.
      Run by the AshOban settle_usage trigger (every 15 minutes for running
      pods). See fluxvale-bzf.4.
      """

      require_atomic? false
      accept []

      change FluxVale.Infrastructure.Pod.SettleUsage
    end

    update :mark_deploy_error do
      description "Error handler for the AshOban deploy trigger. Sets pod status to :error on unexpected job failure."
      require_atomic? false
      accept []
      argument :error, :map, allow_nil?: true

      change fn changeset, _context ->
        # The :error argument is passed by AshOban (an Ash error class) but is not
        # incorporated into status_message — the normal K8s error path
        # (perform_k8s_deploy) already writes a detailed message via update_pod_status.
        # This handler only fires on unexpected crashes that bypass that path.
        changeset
        |> Ash.Changeset.force_change_attribute(:status, :error)
        |> Ash.Changeset.force_change_attribute(:status_message, "Deploy job failed unexpectedly")
      end
    end

    update :mark_teardown_error do
      description """
      Error handler for the AshOban teardown trigger. Flips pod status to :error
      after teardown retries are exhausted, so the failed deletion is visible and
      the user can retry. Keeps the namespace so a retry can find the K8s resources.
      """

      require_atomic? false
      accept []
      argument :error, :map, allow_nil?: true

      change fn changeset, _context ->
        # The :error argument is the Ash error class from the final failed attempt;
        # the detailed per-attempt reason lives in the Oban job's errors array
        # (visible in the Oban dashboard) for observability.
        changeset
        |> Ash.Changeset.force_change_attribute(:status, :error)
        |> Ash.Changeset.force_change_attribute(
          :status_message,
          "Pod teardown failed; retry delete to attempt again"
        )
      end
    end

    update :stop do
      description "Stops the pod by scaling the Deployment to 0 replicas."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.status == :running do
          Ash.Changeset.after_action(changeset, fn _changeset, pod ->
            with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
                 {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster),
                 {:ok, _deployment} <- Deployment.scale(kubeconfig, pod.namespace, "app", 0) do
              update_pod_status(pod, :stopped, nil, nil)
            else
              {:error, error} ->
                update_pod_status(pod, :error, pod.namespace, format_deploy_error(error))
            end
          end)
        else
          Ash.Changeset.add_error(
            changeset,
            "cannot stop pod in #{pod.status} state (must be running)"
          )
        end
      end
    end

    update :start do
      description "Starts a stopped pod by scaling the Deployment back to 1."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.status == :stopped do
          Ash.Changeset.after_action(changeset, fn _changeset, pod ->
            with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
                 {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster),
                 {:ok, _deployment} <- Deployment.scale(kubeconfig, pod.namespace, "app", 1) do
              update_pod_status(pod, :starting, nil, "Starting; awaiting readiness")
            else
              {:error, error} ->
                update_pod_status(pod, :error, pod.namespace, format_deploy_error(error))
            end
          end)
        else
          Ash.Changeset.add_error(
            changeset,
            "cannot start pod in #{pod.status} state (must be stopped)"
          )
        end
      end
    end

    update :destroy_k8s do
      description "Tears down all K8s resources in reverse order."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.status in [:deploying, :starting, :running, :stopped, :error] and pod.namespace do
          Ash.Changeset.after_action(changeset, fn _changeset, pod ->
            with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
                 {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster),
                 :ok <- teardown_k8s_resources(kubeconfig, pod) do
              # Reset pod to pending state and clear namespace
              update_pod_status(pod, :pending, nil, "K8s resources destroyed")
            else
              {:error, error} ->
                # Set status to error and return the pod (like deploy does)
                update_pod_status(pod, :error, pod.namespace, format_deploy_error(error))
            end
          end)
        else
          Ash.Changeset.add_error(
            changeset,
            "cannot destroy K8s resources for pod in #{pod.status} state with no namespace"
          )
        end
      end
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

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

    policy action(:delete) do
      # Ownership is enforced by the authorized get_by_id read inside the action;
      # any authenticated actor may invoke it. (fluxvale-h0l)
      authorize_if actor_present()
    end
  end

  validations do
    # user_id is validated present on create, but the relationship has allow_nil? true.
    # This is intentional: SetUserFromActor change runs BEFORE validations (Ash execution
    # order), so the actor's user_id is set before the validation checks for it.
    # allow_nil? true is required so SetUserFromActor can populate the initially-nil field.
    validate present(:user_id),
      on: :create,
      message: "is required"

    # cluster_id, image, and port are derived by change modules (ResolveClusterFromRegion,
    # DeriveFromAppVersion) but have allow_nil? true to avoid auto-validations firing
    # before changes complete. These explicit validations run AFTER changes.
    validate present(:cluster_id),
      on: :create,
      message: "is required"

    validate present(:image),
      on: :create,
      message: "is required"

    validate present(:port),
      on: :create,
      message: "is required"

    validate match(:slug, ~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/),
      on: :create,
      message: "must contain only lowercase alphanumeric characters and hyphens"

    validate string_length(:status_message, max: 500),
      where: [present(:status_message)]

    validate {FluxVale.Infrastructure.Pod.EnvVarValues, []},
      on: [:create, :update]

    validate {FluxVale.Infrastructure.Pod.ValidateEnvVarsAgainstSchema, []},
      on: :create,
      where: [present(:app_version_id)]

    validate compare(:port, greater_than_or_equal_to: 1, less_than_or_equal_to: 65_535),
      on: [:create, :update],
      message: "must be a valid port number (1-65535)"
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

    attribute :namespace, :string do
      allow_nil? true
      public? true
    end

    attribute :image, :string do
      allow_nil? true
      public? true
    end

    attribute :port, :integer do
      allow_nil? true
      public? true
    end

    attribute :status, FluxVale.Infrastructure.Pod.Status do
      allow_nil? false
      default :pending
      public? true
    end

    attribute :status_message, :string do
      allow_nil? true
      public? true
    end

    attribute :deployed_at, :utc_datetime_usec do
      allow_nil? true
      public? true
      writable? true
    end

    # Metering anchor: the start of the Pod's current running interval. Read by
    # FluxVale.Billing.settle_pod/1 to compute CPU/RAM usage over
    # [running_since, now]. Populated on entering :running and cleared on leaving
    # it (CPU/RAM billing stops on stop). Internal — not JSON:API-exposed
    # (public? false), so it produces no types.ts churn. See fluxvale-bzf.4.
    attribute :running_since, :utc_datetime_usec do
      allow_nil? true
      public? false
    end

    # Metering anchor: the start of the Pod's current STORAGE billing interval.
    # Unlike running_since, this PERSISTS across stop/start — the PVC still
    # exists and accrues storage cost while the pod is stopped. Set on first
    # entry to :running (only if nil), advanced by each settlement, and cleared
    # only on teardown (which hard-deletes the row). Read by settle_pod/1 to
    # compute storage usage over [storage_metering_since, now]. See fluxvale-06h.
    attribute :storage_metering_since, :utc_datetime_usec do
      allow_nil? true
      public? false
    end

    attribute :cpu_cores, :decimal do
      allow_nil? false
      default 0.5
      public? true
    end

    attribute :memory_mb, :integer do
      allow_nil? false
      default 256
      public? true
    end

    attribute :storage_gb, :integer do
      allow_nil? false
      default 0
      public? true
    end

    attribute :sftp_enabled, :boolean do
      allow_nil? false
      default false
      public? true
    end

    attribute :env_vars, :map do
      allow_nil? false
      default %{}
      public? true
    end

    attribute :subdomain, :string do
      allow_nil? false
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
    belongs_to :cluster, Cluster do
      allow_nil? true
      public? true
    end

    belongs_to :user, User do
      allow_nil? true
      public? true
    end

    belongs_to :app_version, AppVersion do
      allow_nil? true
      public? true
    end

    has_one :sftp_credential, FluxVale.Infrastructure.SftpCredential do
      public? true
    end
  end

  identities do
    identity :unique_slug_per_cluster, [:slug, :cluster_id]
  end

  @dialyzer [{:nowarn_function, resolve_kubeconfig_from_cluster: 1}]

  @doc """
  Performs the K8s deployment for a pod whose status is :deploying.

  Creates all K8s resources (Namespace → PVC → Secret → Deployment → Service →
  Ingress → custom domains) and transitions the pod to :starting on success (K8s
  resources applied; awaiting replica readiness) or :error on failure. The status
  reconciler later promotes :starting → :running once readyReplicas match. Returns
  `{:ok, pod}` in both cases (the status field reflects the outcome). Called by the
  PerformDeploy change (AshOban trigger action).
  """
  @spec perform_k8s_deploy(%__MODULE__{status: :deploying}) :: {:ok, %__MODULE__{}}
  def perform_k8s_deploy(%{status: :deploying} = pod) do
    ns = pod.namespace

    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster) do
      case deploy_k8s_resources(kubeconfig, ns, pod, cluster) do
        :ok ->
          update_pod_status(pod, :starting, ns, "Deployed to Kubernetes; awaiting readiness")

        {:error, error} ->
          update_pod_status(pod, :error, ns, format_deploy_error(error))
      end
    else
      {:error, error} ->
        update_pod_status(pod, :error, ns, format_deploy_error(error))
    end
  end

  @spec perform_k8s_deploy(%__MODULE__{}) :: {:ok, %__MODULE__{}}
  def perform_k8s_deploy(pod) do
    {:ok, pod}
  end

  @doc """
  Tears down all K8s resources for a deleting pod, then hard-deletes the row.

  Run by the PerformTeardown change (AshOban `:teardown` trigger). Deletes domains,
  then K8s resources in reverse order (Ingress → Service → Deployment → Secret →
  PVC → Namespace) via the idempotent `teardown_k8s_resources/2`, then
  `Ash.destroy/1`s the pod row. Returns `{:ok, pod}` on success (row deleted).

  On K8s failure it logs a warning and returns `{:error, _}` WITHOUT flipping
  status — the pod stays `:deleting` and Oban retries (teardown is idempotent).
  The trigger's `on_error` handler flips to `:error` once retries are exhausted.
  """
  @spec perform_k8s_teardown(%__MODULE__{status: :deleting}) ::
          {:ok, %__MODULE__{}} | {:error, term()}
  def perform_k8s_teardown(%{status: :deleting} = pod) do
    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster) do
      case teardown_k8s_resources(kubeconfig, pod) do
        :ok ->
          case Ash.destroy(pod, authorize?: false) do
            :ok ->
              {:ok, pod}

            {:error, error} ->
              # A dependent row blocks the delete — surface it so Oban retries /
              # on_error makes it visible rather than silently orphaning the pod.
              # coveralls-ignore-start - defensive: after nilify FK + domain cleanup, Ash.destroy can't fail.
              Logger.warning("Pod #{pod.id} row delete failed: #{inspect(error)}")
              {:error, error}
              # coveralls-ignore-stop
          end

        {:error, error} ->
          Logger.warning("Pod #{pod.id} teardown failed: #{inspect(error)}")
          {:error, error}
      end
    else
      {:error, error} ->
        Logger.warning("Pod #{pod.id} teardown failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @spec perform_k8s_teardown(%__MODULE__{}) :: {:ok, %__MODULE__{}}
  def perform_k8s_teardown(pod) do
    {:ok, pod}
  end

  @deploy_stale_timeout_seconds Application.compile_env(
                                  :flux_vale,
                                  :deploy_stale_timeout_seconds,
                                  300
                                )

  @doc """
  Reconciles the pod's DB status against the real K8s Deployment state.

  Called by the ReconcileStatus change (AshOban `:reconcile_status` trigger, every
  minute). Reads `Deployment.status/3`, computes the target status, and applies a
  transition via `update_status` when it differs. Idempotent — safe to re-run.

  Transition rules:
    - :deploying whose `deployed_at` is older than the stale timeout → :error
      (the deploy job died mid-flight without reaching :starting or :error).
    - :starting + readyReplicas >= replicas → :running.
    - :starting/:running + failed rollout conditions (ReplicaFailure /
      ProgressDeadlineExceeded) → :error (crash-loop / stalled rollout).
    - :starting/:running whose Deployment vanished from the cluster → :error.
    - otherwise → no-op (returns the pod unchanged).

  Note: `deployed_at` (not `updated_at`) is the staleness signal because every
  reconcile run bumps `updated_at` even on a no-op transition.
  """
  @spec reconcile_k8s_status(%__MODULE__{}) :: {:ok, %__MODULE__{}}
  def reconcile_k8s_status(%{status: :deploying} = pod) do
    if stale_deploy?(pod) do
      Logger.warning("Pod #{pod.id} deploy stuck >#{@deploy_stale_timeout_seconds}s; timing out to :error")

      update_pod_status(pod, :error, pod.namespace, "Deploy job stuck; timed out")
    else
      # Deploy job still in flight — :deploying is owned by the deploy job + Oban
      # retry/on_error machinery. Don't fight it; only time it out if it's stuck.
      {:ok, pod}
    end
  end

  def reconcile_k8s_status(%{status: status} = pod) when status in [:starting, :running] do
    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster) do
      case Deployment.status(kubeconfig, pod.namespace, "app") do
        {:ok, deployment_status} ->
          transition_for(pod, deployment_status)

        {:error, %Error{reason: :not_found}} ->
          Logger.warning("Pod #{pod.id}: Deployment not found in cluster; marking :error")

          update_pod_status(pod, :error, pod.namespace, "Deployment not found in cluster")

        {:error, _error} ->
          # Transient K8s API read failure — don't flip status on a failed read.
          {:ok, pod}
      end
    else
      # Cluster/kubeconfig resolution failure — don't flip status on config errors.
      {:error, _error} ->
        {:ok, pod}
    end
  end

  def reconcile_k8s_status(pod), do: {:ok, pod}

  defp stale_deploy?(%{status: :deploying, deployed_at: nil}), do: false

  defp stale_deploy?(%{status: :deploying, deployed_at: deployed_at}) do
    DateTime.diff(DateTime.utc_now(), deployed_at, :second) > @deploy_stale_timeout_seconds
  end

  defp transition_for(pod, %{replicas: desired, ready: ready, conditions: conditions}) do
    cond do
      failed_rollout?(conditions) ->
        message = rollout_failure_message(conditions)

        Logger.warning("Pod #{pod.id}: failed rollout condition detected; marking :error (#{message})")

        update_pod_status(pod, :error, pod.namespace, message)

      desired > 0 and ready >= desired ->
        if pod.status == :starting do
          update_pod_status(pod, :running, nil, nil)
        else
          {:ok, pod}
        end

      true ->
        # Still progressing (ready < desired, no failure condition yet), or desired == 0
        # (e.g. externally scaled to 0). Either way, no autonomous decision — no-op.
        {:ok, pod}
    end
  end

  defp failed_rollout?(conditions) do
    Enum.any?(conditions, &failure_condition?/1)
  end

  # A True ReplicaFailure or a ProgressDeadlineExceeded Progressing condition
  # both signal that the rollout has failed (crash-loop, image pull failure, etc.).
  defp failure_condition?(%{"type" => "ReplicaFailure", "status" => "True"}), do: true

  defp failure_condition?(%{"type" => "Progressing", "status" => "False", "reason" => "ProgressDeadlineExceeded"}),
    do: true

  defp failure_condition?(_condition), do: false

  defp rollout_failure_message(conditions) do
    cond do
      message = condition_message(conditions, "ReplicaFailure") ->
        "Deployment failed: #{message}"

      message = condition_message(conditions, "Progressing") ->
        "Deployment failed: #{message}"

      true ->
        "Deployment failed: rollout stalled"
    end
  end

  defp condition_message(conditions, type) do
    case Enum.find(conditions, &(&1["type"] == type)) do
      %{"reason" => reason, "message" => message}
      when is_binary(reason) and is_binary(message) ->
        "#{reason}: #{message}"

      %{"reason" => reason} when is_binary(reason) ->
        reason

      _no_match ->
        nil
    end
  end

  defp deploy_k8s_resources(kubeconfig, ns, pod, cluster) do
    with {:ok, _namespace} <- Namespace.create(kubeconfig, ns, %{}),
         {:ok, _pvc} <- maybe_create_pvc(kubeconfig, ns, pod),
         {:ok, _secret} <- maybe_create_secret(kubeconfig, ns, pod),
         # Sidecar admin Secret must exist before the Deployment: the sftpgo
         # container env references it via secretKeyRef, so creating it after
         # risks a transient CreateContainerConfigError that the reconciler
         # could read as a ReplicaFailure and demote the pod to :error.
         {:ok, _sftp_admin_secret} <- maybe_create_sftp_admin_secret(kubeconfig, ns, pod),
         {:ok, _deployment} <- Deployment.create(kubeconfig, ns, "app", deploy_spec(pod)),
         {:ok, _service} <- Service.create(kubeconfig, ns, "app", service_spec(pod)),
         {:ok, _sftp_service} <- maybe_create_sftp_service(kubeconfig, ns, pod),
         {:ok, _sftp_creds} <- maybe_provision_sftp_creds(pod),
         {:ok, _ingress} <-
           Ingress.create(kubeconfig, ns, "app-ingress", ingress_spec(pod, cluster)) do
      deploy_custom_domains(kubeconfig, ns, pod)
      :ok
    end
  end

  defp resolve_kubeconfig_from_cluster(cluster) do
    case cluster.kubeconfig_path do
      nil ->
        Client.kubeconfig()

      path ->
        if File.exists?(path) do
          # coveralls-ignore-start
          # defensive: hard to test file read errors without complex mocking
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

  defp teardown_k8s_resources(kubeconfig, pod) do
    namespace = pod.namespace

    # Delete domain records first — the domains FK has ON DELETE RESTRICT, so
    # the pod can't be deleted while domains reference it. Per-domain K8s
    # resources (IngressRoute + Certificate) live in the pod's namespace and
    # are garbage-collected when the namespace is deleted below.
    teardown_custom_domains(pod)

    # Deprovision SFTP creds before tearing down K8s resources: the gateway
    # user is a global SFTPGo resource (namespace GC won't touch it), and the
    # sftp_credentials FK is RESTRICT so the row must clear before pod destroy.
    # Best-effort — a transient gateway outage must not block teardown.
    SftpCredentialOperations.deprovision_on_teardown(pod)

    with {:ok, _ingress} <- safe_delete(Ingress, kubeconfig, namespace, "app-ingress"),
         {:ok, _sftp_service} <- safe_delete(Service, kubeconfig, namespace, "sftpgo"),
         {:ok, _service} <- safe_delete(Service, kubeconfig, namespace, "app"),
         {:ok, _deployment} <- safe_delete(Deployment, kubeconfig, namespace, "app"),
         {:ok, _secret} <- safe_delete(Secret, kubeconfig, namespace, "app-env"),
         {:ok, _pvc} <- safe_delete(PersistentVolumeClaim, kubeconfig, namespace, "app-data"),
         {:ok, _namespace} <- safe_delete_namespace(kubeconfig, namespace) do
      :ok
    end
  end

  defp teardown_custom_domains(pod) do
    case Domain.get_by_pod(pod.id, authorize?: false) do
      {:ok, domains} ->
        # Delete domain DB records directly (bypassing Domain.destroy's K8s
        # cleanup) — namespace deletion below garbage-collects per-domain K8s
        # resources. Using Repo.delete/1 so a K8s error can't block pod teardown.
        Enum.each(domains, &delete_domain_record/1)

      # coveralls-ignore-next-line - defensive: Domain.get_by_pod DB failure during teardown
      {:error, _error} ->
        :ok
    end
  end

  defp delete_domain_record(domain) do
    case FluxVale.Repo.delete(domain) do
      {:ok, _domain} -> :ok
      # coveralls-ignore-next-line - defensive: Repo.delete failure on a valid struct is unlikely
      {:error, _error} -> :ok
    end
  end

  defp safe_delete(module, kubeconfig, namespace, name) do
    case module.delete(kubeconfig, namespace, name) do
      :ok -> {:ok, nil}
      {:error, %Error{reason: :not_found}} -> {:ok, nil}
      {:error, _error} = error -> error
    end
  end

  defp safe_delete_namespace(kubeconfig, namespace) do
    case Namespace.delete(kubeconfig, namespace) do
      :ok -> {:ok, nil}
      {:error, %Error{reason: :not_found}} -> {:ok, nil}
      {:error, _error} = error -> error
    end
  end

  defp update_pod_status(pod, status, namespace, status_message) do
    base_updates = %{
      status: status,
      status_message: status_message
    }

    updates =
      if namespace do
        Map.put(base_updates, :namespace, namespace)
      else
        base_updates
      end

    pod
    |> Ash.Changeset.for_update(:update_status, updates, authorize?: false)
    |> Ash.update()
  end

  defp maybe_create_pvc(kubeconfig, namespace, %{storage_gb: storage_gb} = _pod) when storage_gb > 0 do
    PersistentVolumeClaim.create(kubeconfig, namespace, "app-data", %{
      size: "#{storage_gb}Gi"
    })
  end

  defp maybe_create_pvc(_kubeconfig, _namespace, _pod), do: {:ok, nil}

  defp maybe_create_secret(kubeconfig, namespace, %{env_vars: env_vars}) when map_size(env_vars) > 0 do
    Secret.create(kubeconfig, namespace, "app-env", env_vars)
  end

  defp maybe_create_secret(_kubeconfig, _namespace, _pod), do: {:ok, nil}

  defp maybe_create_sftp_service(kubeconfig, namespace, %{sftp_enabled: true, storage_gb: gb}) when gb > 0 do
    Service.create(kubeconfig, namespace, "sftpgo", %{
      port: 2022,
      target_port: 2022,
      selector: %{"app.kubernetes.io/name" => "app"}
    })
  end

  defp maybe_create_sftp_service(_kubeconfig, _namespace, _pod), do: {:ok, nil}

  defp maybe_provision_sftp_creds(%{sftp_enabled: true, storage_gb: gb} = pod) when gb > 0 do
    SftpCredentialOperations.provision_on_deploy(pod)
  end

  defp maybe_provision_sftp_creds(_pod), do: {:ok, nil}

  @sftp_admin_secret "sftpgo-sidecar-admin"
  @default_admin_password "admin"

  defp maybe_create_sftp_admin_secret(kubeconfig, namespace, %{sftp_enabled: true, storage_gb: gb}) when gb > 0 do
    Secret.create(kubeconfig, namespace, @sftp_admin_secret, %{
      "SFTPGO_DEFAULT_ADMIN_PASSWORD" => sidecar_admin_password()
    })
  end

  defp maybe_create_sftp_admin_secret(_kubeconfig, _namespace, _pod), do: {:ok, nil}

  defp sidecar_admin_password do
    config = Application.get_env(:flux_vale, :sftp_go, [])
    Keyword.get(config, :admin_password, @default_admin_password)
  end

  # Creates per-domain IngressRoute + Certificate for verified/active domains.
  # Non-fatal: a failing domain is marked :error but the pod still reaches :running.
  defp deploy_custom_domains(kubeconfig, namespace, pod) do
    case Domain.get_by_pod(pod.id, authorize?: false) do
      {:ok, domains} ->
        for domain <- domains, domain.status in [:verified, :active] do
          create_domain_k8s_resources(kubeconfig, namespace, domain)
        end

      # coveralls-ignore-next-line - defensive: Domain.get_by_pod DB failure
      {:error, _error} ->
        :ok
    end
  end

  defp create_domain_k8s_resources(kubeconfig, namespace, domain) do
    sanitized = String.replace(domain.name, ".", "-")
    secret_name = "#{sanitized}-tls"
    resource_name = "app-ingress-#{sanitized}"

    with {:ok, _cert} <-
           Certificate.create(kubeconfig, namespace, sanitized, %{
             domain: domain.name,
             secret_name: secret_name,
             issuer: "letsencrypt-production-http01"
           }),
         {:ok, _ingress} <-
           Ingress.create(kubeconfig, namespace, resource_name, %{
             host: domain.name,
             service_name: "app",
             service_port: 80,
             tls: true,
             tls_secret_name: secret_name
           }) do
      :ok
    else
      # coveralls-ignore-next-line - defensive: failure path marks domain :error
      {:error, _error} ->
        mark_domain_error(domain)
    end
  end

  defp mark_domain_error(domain) do
    domain
    |> Ash.Changeset.for_update(
      :update_status,
      %{
        status: :error,
        status_message: "Failed during pod deploy"
      },
      authorize?: false
    )
    |> Ash.update()
  end

  defp deploy_spec(pod) do
    %{
      image: pod.image,
      port: pod.port,
      cpu: Decimal.to_float(pod.cpu_cores),
      memory: pod.memory_mb,
      env: pod.env_vars,
      storage_mount: storage_mount_path(pod),
      pvc_name: if(pod.storage_gb > 0, do: "app-data"),
      sftp_enabled: pod.sftp_enabled
    }
  end

  defp service_spec(pod) do
    %{
      port: 80,
      target_port: pod.port,
      selector: %{"app.kubernetes.io/name" => "app"}
    }
  end

  defp ingress_spec(pod, cluster) do
    domain = cluster.domain || "localhost"
    tls_enabled = domain != "localhost"

    %{
      subdomain: pod.subdomain,
      service_name: "app",
      service_port: 80,
      tls: tls_enabled,
      tls_secret_name: if(tls_enabled, do: tls_secret_name(domain)),
      domain: domain
    }
  end

  defp tls_secret_name(domain) do
    "wildcard-#{String.replace(domain, ".", "-")}-tls"
  end

  defp storage_mount_path(%{storage_gb: gb}) when gb > 0, do: "/data"
  defp storage_mount_path(_pod), do: nil

  defp format_deploy_error(error) do
    case error do
      %{message: message} when is_binary(message) ->
        "Deploy failed: #{message}"

      message when is_binary(message) ->
        "Deploy failed: #{message}"

      # coveralls-ignore-start - defensive: all K8s errors have message field or are strings
      other ->
        "Deploy failed: #{inspect(other)}"

        # coveralls-ignore-stop
    end
  end
end
