import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/api/client";
import { withRelationships } from "@/api/jsonapi";
import type { PodStatus, PodWithRelationships } from "@/api/pod-types";
import { queryKeys } from "@/api/hooks";

const POLL_TIMEOUT_MS = 2 * 60 * 1000; // 2 minutes max polling duration

/**
 * Hook to poll for pod status changes after lifecycle operations.
 * Polls every 2 seconds until the pod reaches the target status,
 * encounters an error, or the 2-minute timeout expires.
 */
export function usePollPodStatus(id: string, targetStatus: PodStatus) {
  // Use lazy state initialization to capture start time once on mount
  const [startTime] = useState(() => Date.now());

  return useQuery({
    queryKey: [...queryKeys.pods.detail(id), "poll"],
    queryFn: async (): Promise<PodWithRelationships> => {
      const response = await api.pods.get(id);
      return withRelationships(response.data, {
        cluster: "clusterId",
        user: "userId",
      }) as unknown as PodWithRelationships;
    },
    refetchInterval: (query) => {
      const pod = query.state.data;
      if (!pod) return false;
      if (pod.status === targetStatus) return false;
      if (pod.status === "error") return false;
      if (Date.now() - startTime > POLL_TIMEOUT_MS) return false;
      return 2000; // Poll every 2 seconds
    },
    enabled: !!id,
  });
}
