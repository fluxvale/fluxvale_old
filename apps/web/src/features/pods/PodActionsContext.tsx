import { createContext, useContext, useState, useMemo, useCallback, type ReactNode } from "react";
import { useDeployPod, useStopPod, useStartPod, useDeletePod, useDestroyK8s } from "@/api/hooks";
import type { UseMutateAsyncFunction } from "@tanstack/react-query";

export type ActionType = "deploy" | "start" | "stop" | "destroyK8s" | "delete";

interface MutationState<TData = unknown> {
  /** True if ANY pod is being acted on (not specific to this pod). Use loadingPodId to check specific pod. */
  isAnyPodPending: boolean;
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
  // Using useState (not refs) to ensure re-renders when loading state changes
  const [loadingPodIds, setLoadingPodIds] = useState<Record<ActionType, string | null>>({
    deploy: null,
    start: null,
    stop: null,
    destroyK8s: null,
    delete: null,
  });

  const deployMutation = useDeployPod();
  const stopMutation = useStopPod();
  const startMutation = useStartPod();
  const deleteMutation = useDeletePod();
  const destroyK8sMutation = useDestroyK8s();

  // Create wrapped mutateAsync functions that track loading state per pod
  // useCallback ensures these are stable references
  const wrapMutateAsync = useCallback(
    <TData,>(
      mutateAsync: UseMutateAsyncFunction<TData, Error, string, unknown>,
      action: ActionType
    ): UseMutateAsyncFunction<TData, Error, string, unknown> => {
      return async (podId: string) => {
        setLoadingPodIds((prev) => ({ ...prev, [action]: podId }));
        try {
          const result = await mutateAsync(podId);
          return result;
        } finally {
          // IMPORTANT: Using `finally` without `catch` intentionally propagates errors to callers.
          // This ensures errors bubble up to React Query's onError handlers and UI error boundaries.
          // The finally block only clears loading state - it doesn't interfere with error propagation.
          // This prevents race conditions when multiple pods have the same action running concurrently
          setLoadingPodIds((prev) => {
            // If another mutation has started for this action type, don't clear it
            if (prev[action] !== podId) {
              return prev;
            }
            return { ...prev, [action]: null };
          });
        }
      };
    },
    []
  );

  // Create stable wrapped mutation functions once
  const wrappedMutations = useMemo(
    () => ({
      deploy: wrapMutateAsync(deployMutation.mutateAsync, "deploy"),
      stop: wrapMutateAsync(stopMutation.mutateAsync, "stop"),
      start: wrapMutateAsync(startMutation.mutateAsync, "start"),
      destroyK8s: wrapMutateAsync(destroyK8sMutation.mutateAsync, "destroyK8s"),
      delete: wrapMutateAsync(deleteMutation.mutateAsync, "delete"),
    }),
    [
      deployMutation.mutateAsync,
      stopMutation.mutateAsync,
      startMutation.mutateAsync,
      destroyK8sMutation.mutateAsync,
      deleteMutation.mutateAsync,
      wrapMutateAsync,
    ]
  );

  // Build the mutations object at render time to access current values
  // This avoids having frequently-changing values (isPending, error) in the memo dependency array
  // The mutations object reference changes when loadingPodIds changes (via setLoadingPodIds)
  // which triggers the context consumers to re-render with the new loading state
  const mutations = useMemo(
    () => ({
      deploy: {
        isAnyPodPending: deployMutation.isPending,
        mutateAsync: wrappedMutations.deploy,
        error: deployMutation.error,
        loadingPodId: loadingPodIds.deploy,
      },
      stop: {
        isAnyPodPending: stopMutation.isPending,
        mutateAsync: wrappedMutations.stop,
        error: stopMutation.error,
        loadingPodId: loadingPodIds.stop,
      },
      start: {
        isAnyPodPending: startMutation.isPending,
        mutateAsync: wrappedMutations.start,
        error: startMutation.error,
        loadingPodId: loadingPodIds.start,
      },
      destroyK8s: {
        isAnyPodPending: destroyK8sMutation.isPending,
        mutateAsync: wrappedMutations.destroyK8s,
        error: destroyK8sMutation.error,
        loadingPodId: loadingPodIds.destroyK8s,
      },
      delete: {
        isAnyPodPending: deleteMutation.isPending,
        mutateAsync: wrappedMutations.delete,
        error: deleteMutation.error,
        loadingPodId: loadingPodIds.delete,
      },
    }),
    // Only depend on loadingPodIds (which changes when actions start/stop)
    // and the stable wrapped mutation functions
    // The isPending/error values are read at render time, so they're always current
    [loadingPodIds, wrappedMutations]
  );

  // Memoize the context value to prevent unnecessary re-renders
  // The context value only changes when the mutations object changes
  // which only happens when loadingPodIds changes
  const contextValue = useMemo(() => ({ mutations }), [mutations]);

  return <PodActionsContext.Provider value={contextValue}>{children}</PodActionsContext.Provider>;
}
