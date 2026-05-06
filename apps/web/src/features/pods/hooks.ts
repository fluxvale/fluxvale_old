/**
 * Pod feature hooks
 *
 * Re-exports pod-related hooks from the API layer for feature-level consistency.
 * This follows the same pattern as features/auth/hooks.ts.
 */

export {
  usePods,
  usePod,
  useClusters,
  useCreatePod,
  useDeletePod,
  useDeployPod,
  useStopPod,
  useStartPod,
  useDestroyK8s,
  type UsePodsOptions,
  type UsePodOptions,
} from "@/api/hooks";
