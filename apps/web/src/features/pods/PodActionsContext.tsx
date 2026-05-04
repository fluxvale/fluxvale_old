import { createContext, useContext, useState, useMemo, type ReactNode } from "react";
import { useDeployPod, useStopPod, useStartPod, useDeletePod, useDestroyK8s } from "@/api/hooks";
import type { UseMutateAsyncFunction } from "@tanstack/react-query";

export type ActionType = "deploy" | "start" | "stop" | "destroyK8s" | "delete";

interface MutationState<TData = unknown> {
  isPending: boolean;
  mutateAsync: UseMutateAsyncFunction<TData, Error, string, unknown>;
  error: Error | null;
  /** The ID of the pod currently being acted upon, or null if idle */
  loadingPodId: string | null;
}

interface PodActionsContextValue {
  mutations: Record<ActionType, MutationState>;
}

const PodActionsContext = createContext<PodActionsContextValue | null>(null);

/** Hook to access pod action mutations from within PodActionsProvider */
export function usePodActionsContext() {
  const context = useContext(PodActionsContext);
  if (!context) {
    throw new Error("usePodActionsContext must be used within PodActionsProvider");
  }
  return context;
}

interface PodActionsProviderProps {
  children: ReactNode;
}

/** Provider component that creates pod action mutations once per page */
export function PodActionsProvider({ children }: PodActionsProviderProps) {
  // Track which pod is currently being processed for each action type
  const [loadingPodIds, setLoadingPodIds] = useState<Record<ActionType, string | null>>({
    deploy: null,
    start: null,
    stop: null,
    destroyK8s: null,
    delete: null,
  });

  const createWrappedMutation = <TData,>(
    mutation: {
      isPending: boolean;
      mutateAsync: UseMutateAsyncFunction<TData, Error, string, unknown>;
      error: Error | null;
    },
    action: ActionType
  ): MutationState<TData> => ({
    isPending: mutation.isPending,
    mutateAsync: async (podId: string) => {
      setLoadingPodIds((prev) => ({ ...prev, [action]: podId }));
      try {
        const result = await mutation.mutateAsync(podId);
        return result;
      } finally {
        setLoadingPodIds((prev) => ({ ...prev, [action]: null }));
      }
    },
    error: mutation.error,
    loadingPodId: loadingPodIds[action],
  });

  const deployMutation = useDeployPod();
  const stopMutation = useStopPod();
  const startMutation = useStartPod();
  const deleteMutation = useDeletePod();
  const destroyK8sMutation = useDestroyK8s();

  // Memoize the mutations object to prevent cascading re-renders
  const mutations = useMemo(
    () => ({
      deploy: createWrappedMutation(deployMutation, "deploy"),
      stop: createWrappedMutation(stopMutation, "stop"),
      start: createWrappedMutation(startMutation, "start"),
      destroyK8s: createWrappedMutation(destroyK8sMutation, "destroyK8s"),
      delete: createWrappedMutation(deleteMutation, "delete"),
    }),
    // Only recreate when loadingPodIds change (the state we track per-pod)
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [
      loadingPodIds.deploy,
      loadingPodIds.stop,
      loadingPodIds.start,
      loadingPodIds.destroyK8s,
      loadingPodIds.delete,
    ]
  );

  // Memoize the context value to prevent unnecessary re-renders
  const contextValue = useMemo(() => ({ mutations }), [mutations]);

  return <PodActionsContext.Provider value={contextValue}>{children}</PodActionsContext.Provider>;
}
