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

  alias Ash.Error.Changes.InvalidAttribute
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
  alias FluxVale.Clients.SftpGo
  alias FluxVale.Identity.User
  alias FluxVale.Infrastructure.Cluster
  alias FluxVale.Infrastructure.Domain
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
      delete :destroy

      patch :deploy, route: "/:id/deploy"
      patch :stop, route: "/:id/stop"
      patch :start, route: "/:id/start"
      patch :destroy_k8s, route: "/:id/destroy-k8s"

      patch :enable_sftp,
        route: "/:id/sftp/enable",
        # coveralls-ignore-start - JSON:API response-layer fn; exercised via HTTP, not unit tests
        metadata: fn _subject, result, _request ->
          %{credentials: Map.get(result.__metadata__, :sftp_credentials, %{})}
        end

      patch :rotate_sftp,
        route: "/:id/sftp/rotate",
        metadata: fn _subject, result, _request ->
          %{credentials: Map.get(result.__metadata__, :sftp_credentials, %{})}
          # coveralls-ignore-stop
        end

      patch :disable_sftp, route: "/:id/sftp/disable"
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
        where expr(status == :running and not is_nil(running_since))
        worker_module_name __MODULE__.SettleUsage.Worker
        scheduler_module_name __MODULE__.SettleUsage.Scheduler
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
    define :get_by_id, args: [:id]
    define :get_by_slug_and_cluster, args: [:slug, :cluster_id]
    define :deploy
    define :stop
    define :start
    define :destroy_k8s
    define :enable_sftp
    define :rotate_sftp
    define :disable_sftp
    define :perform_reconcile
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

      change fn changeset, _context ->
        pod = changeset.data

        if pod.status in [:deploying, :starting, :running, :stopped, :error] and pod.namespace do
          Ash.Changeset.before_action(changeset, fn cs ->
            case Cluster.get_by_id(pod.cluster_id, authorize?: false) do
              {:ok, cluster} ->
                case resolve_kubeconfig_from_cluster(cluster) do
                  {:ok, kubeconfig} ->
                    case teardown_k8s_resources(kubeconfig, pod) do
                      :ok -> cs
                      {:error, error} -> Ash.Changeset.add_error(cs, error)
                    end

                  {:error, error} ->
                    Ash.Changeset.add_error(cs, error)
                end

              # coveralls-ignore-start
              # defensive: FK constraint ensures cluster exists in practice
              {:error, error} ->
                Ash.Changeset.add_error(cs, error)
                # coveralls-ignore-stop
            end
          end)
        else
          changeset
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

    update :enable_sftp do
      description "Provisions SFTP credentials on the gateway and enables file access for the pod."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.sftp_enabled do
          Ash.Changeset.add_error(
            changeset,
            field: :sftp_enabled,
            message: "SFTP is already enabled for this pod"
          )
        else
          changeset
          |> Ash.Changeset.force_change_attribute(:sftp_enabled, true)
          |> Ash.Changeset.after_action(fn _cs, pod ->
            case provision_sftp_credentials(pod) do
              {:ok, creds} ->
                {:ok, Ash.Resource.put_metadata(pod, :sftp_credentials, creds)}

              {:error, error} ->
                # Provisioning failed — revert the flag so the pod isn't half-enabled.
                revert_sftp_enabled(pod)
                {:error, sftp_ash_error(error)}
            end
          end)
        end
      end
    end

    update :rotate_sftp do
      description "Rotates the SFTP password and returns the new credentials."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.sftp_enabled do
          Ash.Changeset.after_action(changeset, fn _cs, pod ->
            case rotate_sftp_credentials(pod) do
              {:ok, creds} ->
                {:ok, Ash.Resource.put_metadata(pod, :sftp_credentials, creds)}

              {:error, error} ->
                {:error, sftp_ash_error(error)}
            end
          end)
        else
          Ash.Changeset.add_error(
            changeset,
            field: :sftp_enabled,
            message: "cannot rotate SFTP credentials (SFTP is not enabled)"
          )
        end
      end
    end

    update :disable_sftp do
      description "Revokes SFTP access: deletes the gateway user and credential Secret."
      require_atomic? false
      accept []

      change fn changeset, _context ->
        pod = changeset.data

        if pod.sftp_enabled do
          changeset
          |> Ash.Changeset.force_change_attribute(:sftp_enabled, false)
          |> Ash.Changeset.after_action(fn _cs, pod ->
            case deprovision_sftp_credentials(pod) do
              :ok ->
                {:ok, pod}

              {:error, error} ->
                # Teardown failed — revert the flag so the user can retry.
                revert_sftp_disabled(pod)
                {:error, sftp_ash_error(error)}
            end
          end)
        else
          Ash.Changeset.add_error(
            changeset,
            field: :sftp_enabled,
            message: "SFTP is not enabled for this pod"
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
    # FluxVale.Billing.settle_pod/1 to compute usage over [running_since, now].
    # Populated/cleared by the metering wiring (a follow-up to this PR sets it on
    # transition to :running and clears it on leaving). Internal — not
    # JSON:API-exposed (public? false), so it produces no types.ts churn.
    # See fluxvale-bzf.4.
    attribute :running_since, :utc_datetime_usec do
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
         {:ok, _deployment} <- Deployment.create(kubeconfig, ns, "app", deploy_spec(pod)),
         {:ok, _service} <- Service.create(kubeconfig, ns, "app", service_spec(pod)),
         {:ok, _sftp_service} <- maybe_create_sftp_service(kubeconfig, ns, pod),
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

  ## SFTP credential lifecycle (fluxvale-vfz.10)

  # Name of the K8s Secret holding per-pod SFTP credentials. Parallel to
  # `app-env`; lives in the pod's namespace.
  @sftp_cred_secret "app-sftp-creds"

  defp provision_sftp_credentials(pod) do
    pod_id = to_string(pod.id)
    gateway_password = generate_password()
    sidecar_password = generate_password()
    client = SftpGo.new()
    payload = SftpGo.build_gateway_user(pod_id, gateway_password, sidecar_password)

    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster),
         {:ok, %{"id" => user_id}} <- SftpGo.create_user(client, payload),
         {:ok, _secret} <-
           write_cred_secret(
             kubeconfig,
             pod.namespace,
             pod_id,
             user_id,
             gateway_password,
             sidecar_password
           ) do
      {:ok, sftp_creds_for(pod, gateway_password)}
    else
      # User created but Secret write failed — log the orphan. It's cleaned up
      # at pod destroy (vfz.11) and is harmless (no creds to use it). A retry
      # would conflict; document for ops via the warning log.
      {:error, %Error{}} ->
        Logger.warning(
          "SFTP gateway user '#{payload["username"]}' may be orphaned for pod #{pod.id} " <>
            "after cred Secret write failed; cleaned up at pod destroy"
        )

        {:error, "failed to store SFTP credentials in K8s Secret"}

      {:error, _error} = error ->
        error
    end
  end

  defp rotate_sftp_credentials(pod) do
    pod_id = to_string(pod.id)
    new_password = generate_password()
    client = SftpGo.new()

    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster),
         {:ok, creds_data} <- Secret.get_data(kubeconfig, pod.namespace, @sftp_cred_secret),
         {:ok, user_id} <- fetch_user_id(creds_data),
         sidecar_password = creds_data["SFTPGO_SIDECAR_PASSWORD"],
         payload = SftpGo.build_gateway_user(pod_id, new_password, sidecar_password),
         {:ok, _user} <- SftpGo.update_user(client, user_id, payload),
         {:ok, _secret} <-
           write_cred_secret(
             kubeconfig,
             pod.namespace,
             pod_id,
             user_id,
             new_password,
             sidecar_password
           ) do
      {:ok, sftp_creds_for(pod, new_password)}
    end
  end

  defp deprovision_sftp_credentials(pod) do
    client = SftpGo.new()

    with {:ok, cluster} <- Cluster.get_by_id(pod.cluster_id, authorize?: false),
         {:ok, kubeconfig} <- resolve_kubeconfig_from_cluster(cluster),
         {:ok, creds_data} <- Secret.get_data(kubeconfig, pod.namespace, @sftp_cred_secret),
         {:ok, user_id} <- fetch_user_id(creds_data),
         :ok <- SftpGo.delete_user(client, user_id) do
      safe_delete_secret(kubeconfig, pod.namespace)
    end
  end

  # Reverts sftp_enabled back to false when provisioning fails, so the pod
  # isn't left half-enabled. Logs on failure — the flag diverging from gateway
  # reality is an ops-visible invariant.
  defp revert_sftp_enabled(pod) do
    Logger.warning("Reverting sftp_enabled to false for pod #{pod.id} after provisioning failure")

    pod
    |> Ash.Changeset.for_update(:update_status, %{}, authorize?: false)
    |> Ash.Changeset.force_change_attribute(:sftp_enabled, false)
    |> Ash.update()
  end

  defp revert_sftp_disabled(pod) do
    Logger.warning("Reverting sftp_enabled to true for pod #{pod.id} after teardown failure")

    pod
    |> Ash.Changeset.for_update(:update_status, %{}, authorize?: false)
    |> Ash.Changeset.force_change_attribute(:sftp_enabled, true)
    |> Ash.update()
  end

  defp write_cred_secret(kubeconfig, namespace, pod_id, user_id, gateway_password, sidecar_password) do
    Secret.create(kubeconfig, namespace, @sftp_cred_secret, %{
      "SFTP_USERNAME" => SftpGo.gateway_username(pod_id),
      "SFTP_PASSWORD" => gateway_password,
      "SFTPGO_USER_ID" => to_string(user_id),
      "SFTPGO_SIDECAR_PASSWORD" => sidecar_password
    })
  end

  defp safe_delete_secret(kubeconfig, namespace) do
    case Secret.delete(kubeconfig, namespace, @sftp_cred_secret) do
      :ok -> :ok
      {:error, %Error{reason: :not_found}} -> :ok
      # coveralls-ignore-next-line - defensive: a non-not_found Secret.delete error is rare
      {:error, _error} = error -> error
    end
  end

  # Extracts the numeric SFTPGo user id from the credential Secret data.
  # Returns {:error, ...} if absent/invalid so the `with` chain fails cleanly
  # rather than passing nil to SftpGo.update_user/delete_user (which would
  # raise FunctionClauseError).
  defp fetch_user_id(%{"SFTPGO_USER_ID" => raw}) when is_binary(raw) do
    case parse_user_id(raw) do
      id when is_integer(id) and id > 0 -> {:ok, id}
      _invalid -> {:error, "credential Secret has an invalid SFTPGO_USER_ID"}
    end
  end

  defp fetch_user_id(_missing), do: {:error, "credential Secret is missing SFTPGO_USER_ID"}

  defp sftp_creds_for(pod, password) do
    %{
      hostname: gateway_host(),
      username: SftpGo.gateway_username(pod.id),
      password: password
    }
  end

  # Converts any external error (SftpGo.Error, K8s.Error, string) into a proper
  # Ash error so AshJsonApi serializes it as a 400 instead of crashing with 500.
  defp sftp_ash_error(error) do
    InvalidAttribute.exception(
      field: :sftp_enabled,
      message: format_sftp_error(error)
    )
  end

  defp format_sftp_error(%{message: message}) when is_binary(message), do: message
  defp format_sftp_error(message) when is_binary(message), do: message

  # coveralls-ignore-start - defensive: all known errors have a :message field or are strings
  defp format_sftp_error(other), do: "SFTP operation failed: #{inspect(other)}"
  # coveralls-ignore-stop

  defp gateway_host do
    Application.get_env(:flux_vale, :sftp_go, [])[:gateway_host] || "localhost"
  end

  defp generate_password do
    18
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end

  # Extracts the numeric SFTPGo user id from a base64-decoded Secret string.
  # The nil/integer cases are filtered by fetch_user_id before calling this.
  defp parse_user_id(id_str) when is_binary(id_str) do
    case Integer.parse(id_str) do
      {id, _rest} -> id
      :error -> nil
    end
  end
end
