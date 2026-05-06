import { useRef, useEffect } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { api, ApiError, type User } from "./client";
import { withRelationships, fromJsonApi } from "./jsonapi";
import type {
  CreatePodPayload,
  UpdatePodPayload,
  ClusterAttributes,
  PodWithRelationships,
  PodStatus,
} from "./pod-types";

export const queryKeys = {
  auth: {
    me: ["auth", "me"] as const,
  },
  pods: {
    all: ["pods"] as const,
    detail: (id: string) => ["pods", id] as const,
  },
  clusters: {
    all: ["clusters"] as const,
  },
};

export type { User };

// Polling constants - moved to top of pod hooks section
const TRANSITIONAL_STATUSES: PodStatus[] = ["pending", "deploying"];
const POLL_INTERVAL_MS = 2000; // Poll every 2 seconds
const POLL_TIMEOUT_MS = 2 * 60 * 1000; // 2 minutes max polling duration

/**
 * Hook to fetch current user session.
 * Returns `null` if not authenticated (401).
 */
export function useMe() {
  return useQuery({
    queryKey: queryKeys.auth.me,
    queryFn: async (): Promise<User | null> => {
      try {
        const response = await api.auth.me();
        return response.data ?? null;
      } catch (error: unknown) {
        // Handle 401 as "not authenticated" - return null instead of throwing
        if (error instanceof ApiError && error.status === 401) {
          return null;
        }
        throw error;
      }
    },
    retry: false, // Don't retry on auth failures
    staleTime: 30 * 1000, // 30 seconds - detect session expiry quickly
    refetchOnWindowFocus: true, // Re-check auth when user returns to tab
  });
}

export function useRequestMagicLink() {
  return useMutation({
    mutationFn: (email: string) => api.auth.requestMagicLink(email),
  });
}

/**
 * Hook to verify a magic link token.
 * Note: VerifyHandler component calls API directly instead of using this hook
 * to avoid React Query v5 state synchronization issues that caused stuck UI.
 */
export function useVerifyMagicLink() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: (token: string) => api.auth.verifyMagicLink(token),
    onSuccess: (data) => {
      // Pre-populate cache to prevent race condition where dashboard sees stale null
      queryClient.setQueryData(queryKeys.auth.me, data.user);
    },
  });
}

export function useLogout() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: () => api.auth.logout(),
    onSuccess: () => {
      queryClient.removeQueries({ queryKey: queryKeys.auth.me });
    },
  });
}

// Pod hooks

export interface UsePodsOptions {
  /** Whether any pods are in transitional states and need polling */
  shouldPoll?: boolean;
  /** Key that changes when a new polling session should start (resets timeout) */
  pollingKey?: string | number;
}

/**
 * Hook to fetch all pods.
 * Supports optional polling when any pods are in transitional states.
 */
export function usePods(options: UsePodsOptions = {}) {
  const { shouldPoll = false, pollingKey } = options;

  // Track when polling started for timeout calculation
  const startTimeRef = useRef(0);
  const previousKeyRef = useRef(pollingKey);

  // Reset startTimeRef when pollingKey changes (new deployment started)
  useEffect(() => {
    if (pollingKey !== previousKeyRef.current) {
      startTimeRef.current = 0;
      previousKeyRef.current = pollingKey;
    }
  }, [pollingKey]);

  return useQuery({
    queryKey: queryKeys.pods.all,
    queryFn: async (): Promise<PodWithRelationships[]> => {
      const response = await api.pods.list();
      return response.data.map((r) =>
        withRelationships(r, { cluster: "clusterId" })
      ) as PodWithRelationships[];
    },
    // Enable polling when any pods are in transitional states
    refetchInterval: (query) => {
      const pods = query.state.data;
      if (!shouldPoll || !pods) {
        return false;
      }
      // Check if any pod is in a transitional state
      const hasTransitionalPod = pods.some((p) => TRANSITIONAL_STATUSES.includes(p.status));
      if (!hasTransitionalPod) {
        return false;
      }
      // Check timeout
      if (startTimeRef.current === 0) {
        startTimeRef.current = Date.now();
      }
      if (Date.now() - startTimeRef.current > POLL_TIMEOUT_MS) {
        return false;
      }
      return POLL_INTERVAL_MS;
    },
  });
}

export interface UsePodOptions {
  /** Whether to poll for status updates when pod is in a transitional state */
  shouldPoll?: boolean;
  /** Target status to poll for (stops polling when reached) */
  targetStatus?: PodStatus;
  /** Key that changes when a new polling session should start (resets timeout) */
  pollingKey?: string | number;
}

/**
 * Hook to fetch a single pod by ID.
 * Supports optional polling for status updates during transitional states.
 */
export function usePod(id: string, options: UsePodOptions = {}) {
  const { shouldPoll = false, targetStatus, pollingKey } = options;

  // Track when polling started for timeout calculation
  const startTimeRef = useRef(0);
  const previousKeyRef = useRef(pollingKey);

  // Reset startTimeRef when pollingKey changes (new deployment started)
  useEffect(() => {
    if (pollingKey !== previousKeyRef.current) {
      startTimeRef.current = 0;
      previousKeyRef.current = pollingKey;
    }
  }, [pollingKey]);

  return useQuery({
    queryKey: queryKeys.pods.detail(id),
    queryFn: async (): Promise<PodWithRelationships> => {
      const response = await api.pods.get(id);
      return withRelationships(response.data, {
        cluster: "clusterId",
      }) as PodWithRelationships;
    },
    enabled: !!id,
    // Enable polling when shouldPoll is true and pod is in transitional state
    refetchInterval: (query) => {
      const pod = query.state.data;
      if (!shouldPoll || !pod || !TRANSITIONAL_STATUSES.includes(pod.status)) {
        return false;
      }
      // Check timeout
      if (startTimeRef.current === 0) {
        startTimeRef.current = Date.now();
      }
      if (Date.now() - startTimeRef.current > POLL_TIMEOUT_MS) {
        return false;
      }
      // Stop polling if target status reached
      if (targetStatus && pod.status === targetStatus) {
        return false;
      }
      // Stop polling on error status
      if (pod.status === "error") {
        return false;
      }
      return POLL_INTERVAL_MS;
    },
  });
}

export function useClusters() {
  return useQuery({
    queryKey: queryKeys.clusters.all,
    queryFn: async () => {
      const response = await api.clusters.list();
      return response.data.map(fromJsonApi) as ClusterAttributes[];
    },
    staleTime: 5 * 60 * 1000, // Clusters change rarely
  });
}

export function useCreatePod() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (attrs: CreatePodPayload) => api.pods.create(attrs),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}

export function useUpdatePod() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ id, attrs }: { id: string; attrs: UpdatePodPayload }) =>
      api.pods.update(id, attrs),
    onSuccess: (_data, { id }) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.detail(id) });
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}

export function useDeletePod() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.pods.delete(id),
    onSuccess: (_data, id) => {
      queryClient.removeQueries({ queryKey: queryKeys.pods.detail(id) });
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}

export function useDeployPod() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.pods.deploy(id),
    onSuccess: (_data, id) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.detail(id) });
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}

export function useStopPod() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.pods.stop(id),
    onSuccess: (_data, id) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.detail(id) });
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}

export function useStartPod() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.pods.start(id),
    onSuccess: (_data, id) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.detail(id) });
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}

export function useDestroyK8s() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.pods.destroyK8s(id),
    onSuccess: (_data, id) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.detail(id) });
      queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
    },
  });
}
