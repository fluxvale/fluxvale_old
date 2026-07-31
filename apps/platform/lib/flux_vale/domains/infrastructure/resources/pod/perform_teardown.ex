defmodule FluxVale.Infrastructure.Pod.PerformTeardown do
  @moduledoc """
  Performs the K8s teardown + hard row deletion for a pod.

  Run by the AshOban `:teardown` trigger (background Oban job). Tears down all K8s
  resources via `Pod.teardown_k8s_resources/2`, then hard-deletes the pod row on
  success. On K8s failure it returns an error so Oban retries (transient cluster
  unreachability rides out via bounded backoff); the trigger's `on_error` handler
  flips the pod to `:error` once retries are exhausted.
  """
  use Ash.Resource.Change

  alias Ash.Resource.Change
  alias FluxVale.Infrastructure.Pod

  @impl Change
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn _changeset, pod ->
      Pod.perform_k8s_teardown(pod)
    end)
  end

  @impl Change
  # coveralls-ignore-next-line trivial callback — always false (non-atomic K8s calls in after_action)
  def atomic?, do: false
end
