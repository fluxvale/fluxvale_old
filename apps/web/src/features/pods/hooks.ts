import { useState, useEffect } from "react";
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
 */
export function usePollPodStatus(id: string, targetStatus: PodStatus) {
  const queryClient = useQueryClient();
  // Use mutable object via useState to avoid impure function call during render
  const [startTimeState] = useState(() => ({ current: Date.now() }));
  const [shouldPoll, setShouldPoll] = useState(false);

  // Reset polling state and timeout clock when id or targetStatus changes
  useEffect(() => {
    if (id) {
      startTimeState.current = Date.now();
      setShouldPoll(true);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [id, targetStatus]);

  return useQuery({
    queryKey: [...queryKeys.pods.detail(id), "poll"],
    queryFn: async (): Promise<PodWithRelationships> => {
      const response = await api.pods.get(id);
      const pod = withRelationships(response.data, {
        cluster: "clusterId",
        user: "userId",
      }) as unknown as PodWithRelationships;

      // Update the main pod cache so usePod sees the fresh data
      queryClient.setQueryData(queryKeys.pods.detail(id), pod);

      return pod;
    },
    refetchInterval: (query) => {
      const pod = query.state.data;
      if (!pod || !shouldPoll) return false;
      if (pod.status === targetStatus) return false;
      if (pod.status === "error") return false;
      if (Date.now() - startTimeState.current > POLL_TIMEOUT_MS) return false;
      return 2000; // Poll every 2 seconds
    },
    enabled: !!id && shouldPoll,
  });
}
