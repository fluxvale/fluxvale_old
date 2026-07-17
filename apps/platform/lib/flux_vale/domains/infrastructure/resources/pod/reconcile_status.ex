defmodule FluxVale.Infrastructure.Pod.ReconcileStatus do
  @moduledoc """
  Reconciles the pod's DB status against real K8s Deployment state.

  Run by the AshOban `:reconcile_status` trigger (scheduled every minute). Reads
  the live Deployment status and promotes :starting → :running once replicas are
  ready, demotes to :error on crash-loop / failed rollout, and time-outs stuck
  :deploying pods. See `FluxVale.Infrastructure.Pod.reconcile_k8s_status/1`.
  """
  use Ash.Resource.Change

  alias Ash.Resource.Change
  alias FluxVale.Infrastructure.Pod

  @impl Change
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, pod ->
      Pod.reconcile_k8s_status(pod)
    end)
  end

  @impl Change
  # coveralls-ignore-next-line trivial callback — always false (non-atomic K8s calls in after_action)
  def atomic?, do: false
end
