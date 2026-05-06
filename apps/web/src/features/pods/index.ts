// Components
export { PodStatusBadge } from "./components/PodStatusBadge";
export { PodCard } from "./components/PodCard";
export { PodActions } from "./components/PodActions";
export { CreatePodForm } from "./components/CreatePodForm";
export { PodEnvVarEditor } from "./components/PodEnvVarEditor";

// Hooks (re-exported from API layer for feature-level consistency)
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
} from "./hooks";

// Context (for internal use by Pod feature components only)
export { PodActionsProvider } from "./PodActionsContext";
export type { ActionType } from "./PodActionsContext";

// Note: usePodActionsContext is intentionally NOT exported from the barrel.
// It's an internal implementation detail that should only be used by PodActions
// component within the pods feature. Exporting it would expose internal
// coupling that we may want to change later.
