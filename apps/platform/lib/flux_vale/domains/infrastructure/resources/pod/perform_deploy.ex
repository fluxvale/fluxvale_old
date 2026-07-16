defmodule FluxVale.Infrastructure.Pod.PerformDeploy do
  @moduledoc """
  Performs the K8s deployment orchestration for a pod.

  Run by the AshOban `:deploy` trigger (background Oban job). Creates all K8s
  resources (Namespace → PVC → Secret → Deployment → Service → Ingress → custom
  domains) and transitions the pod status to :running on success or :error on failure.
  """
  use Ash.Resource.Change

  alias Ash.Resource.Change
  alias FluxVale.Infrastructure.Pod

  @impl Change
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, pod ->
      Pod.perform_k8s_deploy(pod)
    end)
  end

  @impl Change
  def atomic?, do: false
end
