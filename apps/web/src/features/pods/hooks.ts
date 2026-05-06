import { useRef, useEffect, useCallback } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/api/client";
import { withRelationships } from "@/api/jsonapi";
import type { PodStatus, PodWithRelationships } from "@/api/pod-types";
import { queryKeys } from "@/api/hooks";

const POLL_TIMEOUT_MS = 2 * 60 * 1000; // 2 minutes max polling duration

/**
 * Hook to poll for pod status changes after lifecycle operations.
 * Polls every 2 seconds until the pod reaches the target status,
 * encounters an error, or the 2-minute timeout expires.
 * Updates the same cache entry as usePod so the UI shows fresh data.
 *
 * @param id - The pod ID to poll
 * @param targetStatus - The desired pod status (e.g., "running", "stopped")
 * @param options.pollingKey - Optional key to force reset polling (e.g., action timestamp). When this changes, the polling timer resets.
 */
export function usePollPodStatus(
  id: string,
  targetStatus: PodStatus,
  options?: { pollingKey?: string | number }
) {
  const queryClient = useQueryClient();
  const { pollingKey } = options || {};

  // Use useRef for mutable state that doesn't trigger re-renders
  // Use lazy initializer to avoid calling impure function during render
  const startTimeRef = useRef<number>(0);
  const shouldPollRef = useRef(false);

  // Callback to check if polling should continue - used by refetchInterval
  const checkShouldContinuePolling = useCallback(
    (pod: PodWithRelationships | undefined): boolean => {
      if (!pod || !shouldPollRef.current) return false;
      if (pod.status === targetStatus) return false;
      if (pod.status === "error") return false;
      if (Date.now() - startTimeRef.current > POLL_TIMEOUT_MS) return false;
      return true;
    },
    [targetStatus]
  );

  // Reset polling state and timeout clock when id, targetStatus, or pollingKey changes
  // pollingKey allows callers to force a reset when the same action is triggered multiple times
  useEffect(() => {
    if (id) {
      // Initialize start time here to avoid impure function call during render
      startTimeRef.current = Date.now();
      shouldPollRef.current = true;
    }
  }, [id, targetStatus, pollingKey]);

  const query = useQuery({
    // Include pollingKey in queryKey so React Query treats it as a new query when key changes
    queryKey: [...queryKeys.pods.detail(id), "poll", pollingKey ?? "default"],
    queryFn: async (): Promise<PodWithRelationships> => {
      const response = await api.pods.get(id);
      const pod = withRelationships(response.data, {
        cluster: "clusterId",
        user: "userId",
      }) as PodWithRelationships;

      // Update the main pod cache so usePod sees the fresh data
      queryClient.setQueryData(queryKeys.pods.detail(id), pod);

      // Check if we should stop polling and update shouldPollRef
      if (!checkShouldContinuePolling(pod)) {
        shouldPollRef.current = false;
      }

      return pod;
    },
    refetchInterval: (query) => {
      const pod = query.state.data;
      if (!checkShouldContinuePolling(pod)) return false;
      return 2000; // Poll every 2 seconds
    },
    enabled: !!id,
  });

  return query;
}
