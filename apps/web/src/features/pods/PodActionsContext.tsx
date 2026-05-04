import { createContext, useContext, type ReactNode } from "react";
import { useDeployPod, useStopPod, useStartPod, useDeletePod, useDestroyK8s } from "@/api/hooks";
import type { UseMutateAsyncFunction } from "@tanstack/react-query";

export type ActionType = "deploy" | "start" | "stop" | "destroyK8s" | "delete";

interface MutationState {
  isPending: boolean;
  mutateAsync: UseMutateAsyncFunction<unknown, Error, string, unknown>;
  error: Error | null;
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
  const deployMutation = useDeployPod();
  const stopMutation = useStopPod();
  const startMutation = useStartPod();
  const deleteMutation = useDeletePod();
  const destroyK8sMutation = useDestroyK8s();

  const mutations: Record<ActionType, MutationState> = {
    deploy: deployMutation,
    stop: stopMutation,
    start: startMutation,
    destroyK8s: destroyK8sMutation,
    delete: deleteMutation,
  };

  return <PodActionsContext.Provider value={{ mutations }}>{children}</PodActionsContext.Provider>;
}
