import { useRef, useEffect } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { api, ApiError, type User } from "./client";
import {
  withRelationships,
  fromJsonApi,
  buildIncludedIndex,
  getIncluded,
  type Relationship,
} from "./jsonapi";
import type {
  CreatePodPayload,
  UpdatePodPayload,
  ClusterAttributes,
  PodWithRelationships,
  PodStatus,
} from "./pod-types";
import type { CatalogApp, CategoryAttributes, AppVersionAttributes } from "./catalog-types";
import type { CreateDomainPayload, DomainAttributes, DomainStatus } from "./domain-types";
import { parseConfigurableEnvVars } from "./configurable-env-vars";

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
  catalog: {
    apps: ["catalog", "apps"] as const,
  },
  domains: {
    all: ["domains"] as const,
    forPod: (podId: string) => ["domains", "pod", podId] as const,
  },
};

export type { User };

// Polling constants - moved to top of pod hooks section
const TRANSITIONAL_STATUSES: PodStatus[] = ["pending", "deploying", "starting"];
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

export function useLogout() {
  return useMutation({
    mutationFn: () => api.auth.logout(),
    onSuccess: (data) => {
      // NOTE: Do NOT clear the useMe query cache here.
      // removeQueries triggers useRequireAuth → navigate("/login") → LoginPage
      // auto-redirect to /auth/user/authentik, which overrides the redirect
      // below and silently re-authenticates the user via the still-alive
      // Authentik SSO session. The full page navigation destroys the SPA and
      // clears all cache anyway.
      //
      // When the backend provides an end_session_url (OIDC mode), navigate
      // there so Authentik ends the SSO session and redirects back to /.
      // In dev mode (no URL), just navigate to /.
      window.location.href = data?.end_session_url ?? "/";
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
        withRelationships(r, { cluster: "clusterId", app_version: "appVersionId" })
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
        app_version: "appVersionId",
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

// Catalog hooks

/**
 * Resolve an app's `app_versions` has-many relationship from the compound
 * document's `included` array. Returns versions sorted newest-first by
 * `published_at`, falling back to `inserted_at` when `published_at` is unset.
 */
function resolveAppVersions(
  index: ReturnType<typeof buildIncludedIndex>,
  rel: Relationship | undefined
): AppVersionAttributes[] {
  const data = Array.isArray(rel?.data) ? rel.data : undefined;
  if (!data) return [];
  return (
    data
      .map((d) => getIncluded<AppVersionAttributes>(index, d.type, d.id))
      .filter((v): v is { id: string } & AppVersionAttributes => v !== undefined)
      // Boundary guard: validate the dynamic configurable_env_vars map against
      // our contract (OpenAPI can't express it). Falls back to {} on drift.
      .map((v) => ({
        ...v,
        configurable_env_vars: parseConfigurableEnvVars(v.configurable_env_vars),
      }))
      .sort((a, b) => {
        const ta = a.published_at ?? a.inserted_at;
        const tb = b.published_at ?? b.inserted_at;
        return tb.localeCompare(ta);
      })
  );
}

/**
 * Hook to fetch all catalog apps with their Category and AppVersions resolved
 * from the JSON:API compound document. The backend exposes GET-only endpoints.
 */
export function useApps() {
  return useQuery({
    queryKey: queryKeys.catalog.apps,
    queryFn: async (): Promise<CatalogApp[]> => {
      const response = await api.catalog.apps.list();
      const index = buildIncludedIndex(response.included);

      return response.data.map((resource) => {
        const flat = withRelationships(resource, { category: "categoryId" }) as Omit<
          CatalogApp,
          "category" | "appVersions"
        >;
        const category = getIncluded<CategoryAttributes>(index, "category", flat.categoryId);
        const appVersions = resolveAppVersions(index, resource.relationships?.app_versions);

        return {
          ...flat,
          category,
          appVersions,
        } as CatalogApp;
      });
    },
    staleTime: 60 * 1000,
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

// Domain hooks

// A domain is "settled" once it reaches a terminal state (active or error).
// pending/verified are transitional and should be polled until the backend
// reconciler advances them.
const DOMAIN_TRANSITIONAL_STATUSES: DomainStatus[] = ["pending", "verified"];
const DOMAIN_POLL_INTERVAL_MS = 2000;
// DNS propagation + cert issuance take longer than pod deploys; cap polling so
// a domain stuck in pending (e.g. user never configures DNS) doesn't poll
// forever. Mirrors the pod hooks' POLL_TIMEOUT_MS pattern.
const DOMAIN_POLL_TIMEOUT_MS = 10 * 60 * 1000; // 10 minutes

export interface UseDomainsOptions {
  /** Poll every 2s while any domain is in a transitional state (pending/verified). */
  shouldPoll?: boolean;
}

/**
 * Hook to fetch a pod's domains. Scopes the request to the pod via the
 * `filter[pod_id]` query param. MVP allows at most one custom domain per pod,
 * so the result is typically 0 or 1 entries.
 */
export function useDomains(podId: string, options: UseDomainsOptions = {}) {
  const { shouldPoll = false } = options;

  // Track when polling started so it can be capped (prevents indefinite polling
  // when a domain never reaches a terminal state).
  const startTimeRef = useRef(0);

  return useQuery({
    queryKey: queryKeys.domains.forPod(podId),
    queryFn: async (): Promise<DomainAttributes[]> => {
      const response = await api.domains.list(podId);
      return response.data.map(fromJsonApi) as DomainAttributes[];
    },
    enabled: !!podId,
    refetchInterval: (query) => {
      const domains = query.state.data;
      if (!shouldPoll || !domains) return false;
      if (!domains.some((d) => DOMAIN_TRANSITIONAL_STATUSES.includes(d.status))) {
        // Reset so a future transitional domain (e.g. added after this one
        // settled) gets a fresh polling window instead of inheriting the
        // elapsed time of the prior session.
        startTimeRef.current = 0;
        return false;
      }
      if (startTimeRef.current === 0) startTimeRef.current = Date.now();
      if (Date.now() - startTimeRef.current > DOMAIN_POLL_TIMEOUT_MS) return false;
      return DOMAIN_POLL_INTERVAL_MS;
    },
  });
}

export function useCreateDomain() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (payload: CreateDomainPayload) => api.domains.create(payload),
    onSuccess: (_data, { pod_id }) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.domains.forPod(pod_id) });
    },
  });
}

export function useVerifyDomain() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ id }: { id: string; podId: string }) => api.domains.verify(id),
    onSuccess: (_data, { podId }) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.domains.forPod(podId) });
    },
  });
}

export function useDeleteDomain() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({ id }: { id: string; podId: string }) => api.domains.delete(id),
    onSuccess: (_data, { podId }) => {
      queryClient.invalidateQueries({ queryKey: queryKeys.domains.forPod(podId) });
    },
  });
}
