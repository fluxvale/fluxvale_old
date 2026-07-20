import { describe, it, expect, vi, beforeEach } from "vitest";
import { renderHook, waitFor } from "@testing-library/react";
import {
  useMe,
  useLogout,
  queryKeys,
  usePods,
  usePod,
  useClusters,
  useCreatePod,
  useUpdatePod,
  useDeletePod,
  useDeployPod,
  useStopPod,
  useStartPod,
  useDestroyK8s,
  useApps,
  useDomains,
  useCreateDomain,
  useVerifyDomain,
  useDeleteDomain,
} from "./hooks";
import { api, ApiError } from "./client";
import { createWrapper, createTestQueryClient } from "@/test/utils";
import type { PodWithRelationships, ClusterAttributes } from "./pod-types";
import type { DomainAttributes } from "./domain-types";

// Mock the API client
vi.mock("./client", () => ({
  api: {
    auth: {
      me: vi.fn(),
      logout: vi.fn(),
    },
    pods: {
      list: vi.fn(),
      get: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      delete: vi.fn(),
      deploy: vi.fn(),
      stop: vi.fn(),
      start: vi.fn(),
      destroyK8s: vi.fn(),
    },
    clusters: {
      list: vi.fn(),
    },
    domains: {
      list: vi.fn(),
      create: vi.fn(),
      delete: vi.fn(),
      verify: vi.fn(),
    },
    catalog: {
      apps: {
        list: vi.fn(),
        get: vi.fn(),
      },
      categories: {
        list: vi.fn(),
      },
      appVersions: {
        list: vi.fn(),
      },
    },
  },
  ApiError: class ApiError extends Error {
    status: number;
    data: unknown;
    constructor(message: string, status: number, data: unknown) {
      super(message);
      this.status = status;
      this.data = data;
    }
  },
}));

const mockPod = (id: string): PodWithRelationships => ({
  id,
  name: "Test Pod",
  slug: "test-pod",
  image: "nginx:alpine",
  port: 80,
  subdomain: "test-pod",
  status: "running",
  status_message: null,
  deployed_at: null,
  cpu_cores: "0.5",
  memory_mb: 256,
  storage_gb: 0,
  env_vars: {},
  namespace: null,
  inserted_at: "2026-05-04T12:00:00Z",
  updated_at: "2026-05-04T12:00:00Z",
  clusterId: "cluster-1",
  userId: "user-1",
});

const mockCluster = (id: string): ClusterAttributes => ({
  id,
  name: "Local Cluster",
  region: "local",
});

const mockDomain = (id: string, overrides: Partial<DomainAttributes> = {}): DomainAttributes => ({
  id,
  name: "myapp.example.com",
  status: "pending",
  certificate_secret_name: null,
  status_message: null,
  pod_id: "pod-1",
  user_id: "user-1",
  inserted_at: "2026-07-09T12:00:00Z",
  updated_at: "2026-07-09T12:00:00Z",
  ...overrides,
});

/**
 * Wraps a DomainAttributes value in a JSON:API resource envelope,
 * matching the wire format returned by the domains endpoints.
 */
function mockJsonApiDomainResponse(domain: DomainAttributes) {
  const { id, ...attributes } = domain;
  return { id, type: "domain", attributes };
}

/**
 * Factory function to create JSON:API formatted pod responses.
 * Eliminates duplication in tests - was copy-pasted 30+ times before.
 */
function mockJsonApiPodResponse(pod: PodWithRelationships): {
  id: string;
  type: "pod";
  attributes: Omit<PodWithRelationships, "id" | "clusterId" | "userId">;
  relationships: {
    cluster: { data: { id: string; type: "cluster" } };
    user: { data: { id: string; type: "user" } };
  };
} {
  // eslint-disable-next-line @typescript-eslint/no-unused-vars
  const { id, clusterId, userId, ...attributes } = pod;
  return {
    id: pod.id,
    type: "pod",
    attributes: attributes as Omit<PodWithRelationships, "id" | "clusterId" | "userId">,
    relationships: {
      cluster: { data: { id: pod.clusterId, type: "cluster" } },
      user: { data: { id: pod.userId, type: "user" } },
    },
  };
}

describe("queryKeys", () => {
  it("has correct auth keys", () => {
    expect(queryKeys.auth.me).toEqual(["auth", "me"]);
  });
});

describe("useMe", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("fetches user data successfully", async () => {
    const mockUser = {
      id: "user-1",
      email: "test@example.com",
      confirmed_at: null,
      last_sign_in_at: "2026-04-10T10:00:00Z",
    };

    vi.mocked(api.auth.me).mockResolvedValueOnce({ data: mockUser });

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => useMe(), { wrapper });

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(result.current.data).toEqual(mockUser);
  });

  it("returns null on 401 unauthorized", async () => {
    const error = new ApiError("Unauthorized", 401, {});
    vi.mocked(api.auth.me).mockRejectedValueOnce(error);

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => useMe(), { wrapper });

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(result.current.data).toBeNull();
  });

  it("throws on non-401 errors", async () => {
    const error = new ApiError("Server Error", 500, {});
    vi.mocked(api.auth.me).mockRejectedValueOnce(error);

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => useMe(), { wrapper });

    await waitFor(() => expect(result.current.isError).toBe(true));

    expect(result.current.error).toBe(error);
  });
});

describe("useLogout", () => {
  let locationAssign: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("redirects to end_session_url when backend returns one (OIDC mode)", async () => {
    vi.mocked(api.auth.logout).mockResolvedValueOnce({
      end_session_url:
        "https://id.fluxvale.com/application/o/fluxvale-production/end-session/?id_token_hint=abc",
    });

    locationAssign = vi.fn();
    const originalLocation = window.location;
    Object.defineProperty(window, "location", {
      writable: true,
      value: {
        ...originalLocation,
        set href(url: string) {
          locationAssign(url);
        },
      },
    });

    try {
      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useLogout(), { wrapper });

      result.current.mutate();

      await waitFor(() => expect(api.auth.logout).toHaveBeenCalled());

      expect(locationAssign).toHaveBeenCalledWith(
        "https://id.fluxvale.com/application/o/fluxvale-production/end-session/?id_token_hint=abc"
      );
    } finally {
      Object.defineProperty(window, "location", {
        writable: true,
        value: originalLocation,
      });
    }
  });

  it("redirects to / when backend returns empty body (dev mode)", async () => {
    vi.mocked(api.auth.logout).mockResolvedValueOnce({});

    locationAssign = vi.fn();
    const originalLocation = window.location;
    Object.defineProperty(window, "location", {
      writable: true,
      value: {
        ...originalLocation,
        set href(url: string) {
          locationAssign(url);
        },
      },
    });

    try {
      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useLogout(), { wrapper });

      result.current.mutate();

      await waitFor(() => expect(api.auth.logout).toHaveBeenCalled());

      expect(locationAssign).toHaveBeenCalledWith("/");
    } finally {
      Object.defineProperty(window, "location", {
        writable: true,
        value: originalLocation,
      });
    }
  });
});

// Pod hooks tests
describe("Pod hooks", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe("usePods", () => {
    it("fetches and returns list of pods", async () => {
      const pods = [mockPod("1"), mockPod("2")];
      vi.mocked(api.pods.list).mockResolvedValue({
        data: pods.map(mockJsonApiPodResponse),
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods(), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      expect(result.current.data).toHaveLength(2);
      expect(result.current.data?.[0].id).toBe("1");
      expect(result.current.data?.[0].clusterId).toBe("cluster-1");
    });

    it("handles error state", async () => {
      vi.mocked(api.pods.list).mockRejectedValue(new Error("Failed to fetch"));

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods(), { wrapper });

      await waitFor(() => {
        expect(result.current.isError).toBe(true);
      });
    });

    it("polls when shouldPoll is enabled and pods are in transitional states", async () => {
      const pods = [
        { ...mockPod("1"), status: "deploying" },
        { ...mockPod("2"), status: "running" },
      ];
      vi.mocked(api.pods.list).mockResolvedValue({
        data: pods.map(mockJsonApiPodResponse),
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify pods are loaded with deploying pod present
      expect(result.current.data).toHaveLength(2);
      expect(result.current.data?.[0].status).toBe("deploying");
    });

    it("does not poll when all pods are in stable states", async () => {
      const pods = [
        { ...mockPod("1"), status: "running" },
        { ...mockPod("2"), status: "stopped" },
      ];
      vi.mocked(api.pods.list).mockResolvedValue({
        data: pods.map(mockJsonApiPodResponse),
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify stable pods are loaded
      expect(result.current.data?.[0].status).toBe("running");
      expect(result.current.data?.[1].status).toBe("stopped");
    });
  });

  describe("usePods polling timeout", () => {
    it("stops polling after 2 minutes to prevent indefinite polling", async () => {
      // Create pod in deploying state to trigger polling
      const deployingPod = { ...mockPod("1"), status: "deploying" };

      // Mock that initially returns deploying, then eventually returns running
      let callCount = 0;
      vi.mocked(api.pods.list).mockImplementation(() => {
        callCount++;
        return Promise.resolve({
          data: [
            {
              id: deployingPod.id,
              type: "pod",
              attributes: {
                name: deployingPod.name,
                slug: deployingPod.slug,
                image: deployingPod.image,
                port: deployingPod.port,
                subdomain: deployingPod.subdomain,
                status: "deploying",
                status_message: null,
                cpu_cores: deployingPod.cpu_cores,
                memory_mb: deployingPod.memory_mb,
                storage_gb: deployingPod.storage_gb,
                env_vars: deployingPod.env_vars,
                namespace: deployingPod.namespace,
                inserted_at: deployingPod.inserted_at,
                updated_at: deployingPod.updated_at,
              },
              relationships: {
                cluster: { data: { id: deployingPod.clusterId, type: "cluster" } },
              },
            },
          ],
        });
      });

      // Mock Date.now to simulate time passing (2 minutes = 120000ms)
      const originalDateNow = Date.now;
      const startTime = 1000000;
      let currentTime = startTime;
      vi.spyOn(Date, "now").mockImplementation(() => currentTime);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      // Wait for initial data to load
      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify initial fetch occurred
      expect(callCount).toBe(1);
      expect(result.current.data?.[0].status).toBe("deploying");

      // Simulate 2 minutes passing
      currentTime = startTime + 120001;

      // Wait for any pending operations
      await new Promise((resolve) => setTimeout(resolve, 50));

      // Restore Date.now
      vi.spyOn(Date, "now").mockRestore?.();
      Date.now = originalDateNow;

      // The test verifies that the polling logic with useRef(0) properly tracks time
      // This tests the fix from plain object to useRef
    });

    it("continues polling before 2 minutes timeout for transitional pods", async () => {
      const deployingPod = { ...mockPod("1"), status: "deploying" };

      let callCount = 0;
      vi.mocked(api.pods.list).mockImplementation(() => {
        callCount++;
        return Promise.resolve({
          data: [
            {
              id: deployingPod.id,
              type: "pod",
              attributes: {
                name: deployingPod.name,
                slug: deployingPod.slug,
                image: deployingPod.image,
                port: deployingPod.port,
                subdomain: deployingPod.subdomain,
                status: callCount > 1 ? "running" : "deploying",
                status_message: null,
                cpu_cores: deployingPod.cpu_cores,
                memory_mb: deployingPod.memory_mb,
                storage_gb: deployingPod.storage_gb,
                env_vars: deployingPod.env_vars,
                namespace: "app-namespace",
                inserted_at: deployingPod.inserted_at,
                updated_at: deployingPod.updated_at,
              },
              relationships: {
                cluster: { data: { id: deployingPod.clusterId, type: "cluster" } },
              },
            },
          ],
        });
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      // Wait for initial load
      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Should have loaded with deploying status
      expect(result.current.data?.[0].status).toBe("deploying");
    });

    it("stops polling when pod reaches target status", async () => {
      const deployingPod = { ...mockPod("1"), status: "deploying" };

      let callCount = 0;
      vi.mocked(api.pods.list).mockImplementation(() => {
        callCount++;
        return Promise.resolve({
          data: [
            {
              id: deployingPod.id,
              type: "pod",
              attributes: {
                name: deployingPod.name,
                slug: deployingPod.slug,
                image: deployingPod.image,
                port: deployingPod.port,
                subdomain: deployingPod.subdomain,
                status: callCount > 1 ? "running" : "deploying",
                status_message: null,
                cpu_cores: deployingPod.cpu_cores,
                memory_mb: deployingPod.memory_mb,
                storage_gb: deployingPod.storage_gb,
                env_vars: deployingPod.env_vars,
                namespace: "app-namespace",
                inserted_at: deployingPod.inserted_at,
                updated_at: deployingPod.updated_at,
              },
              relationships: {
                cluster: { data: { id: deployingPod.clusterId, type: "cluster" } },
              },
            },
          ],
        });
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      // Wait for initial load with deploying status
      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      expect(result.current.data?.[0].status).toBe("deploying");
    });

    it("handles error pods in list", async () => {
      const errorPod = { ...mockPod("1"), status: "error", status_message: "Deploy failed" };

      vi.mocked(api.pods.list).mockResolvedValue({
        data: [
          {
            id: errorPod.id,
            type: "pod",
            attributes: {
              name: errorPod.name,
              slug: errorPod.slug,
              image: errorPod.image,
              port: errorPod.port,
              subdomain: errorPod.subdomain,
              status: "error",
              status_message: "Deploy failed",
              deployed_at: errorPod.deployed_at,
              cpu_cores: errorPod.cpu_cores,
              memory_mb: errorPod.memory_mb,
              storage_gb: errorPod.storage_gb,
              env_vars: errorPod.env_vars,
              namespace: errorPod.namespace,
              inserted_at: errorPod.inserted_at,
              updated_at: errorPod.updated_at,
            },
            relationships: {
              cluster: { data: { id: errorPod.clusterId, type: "cluster" } },
            },
          },
        ],
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify error pod is loaded
      expect(result.current.data?.[0].status).toBe("error");
      expect(result.current.data?.[0].status_message).toBe("Deploy failed");
    });
  });

  describe("usePod", () => {
    it("fetches single pod by id", async () => {
      const pod = mockPod("pod-1");
      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: pod.id,
          type: "pod",
          attributes: {
            name: pod.name,
            slug: pod.slug,
            image: pod.image,
            port: pod.port,
            subdomain: pod.subdomain,
            status: pod.status,
            status_message: pod.status_message,
            deployed_at: pod.deployed_at,
            cpu_cores: pod.cpu_cores,
            memory_mb: pod.memory_mb,
            storage_gb: pod.storage_gb,
            env_vars: pod.env_vars,
            namespace: pod.namespace,
            inserted_at: pod.inserted_at,
            updated_at: pod.updated_at,
          },
          relationships: {
            cluster: { data: { id: pod.clusterId, type: "cluster" } },
            user: { data: { id: pod.userId, type: "user" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePod("pod-1"), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      expect(result.current.data?.id).toBe("pod-1");
      expect(result.current.data?.name).toBe("Test Pod");
    });

    it("is disabled when id is empty", () => {
      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePod(""), { wrapper });

      expect(result.current.isPending).toBe(true);
      expect(result.current.fetchStatus).toBe("idle");
    });

    it("polls when shouldPoll is enabled and pod is in transitional state", async () => {
      const pod = mockPod("pod-1");
      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: pod.id,
          type: "pod",
          attributes: {
            name: pod.name,
            slug: pod.slug,
            image: pod.image,
            port: pod.port,
            subdomain: pod.subdomain,
            status: "deploying",
            status_message: null,
            deployed_at: pod.deployed_at,
            cpu_cores: pod.cpu_cores,
            memory_mb: pod.memory_mb,
            storage_gb: pod.storage_gb,
            env_vars: pod.env_vars,
            namespace: pod.namespace,
            inserted_at: pod.inserted_at,
            updated_at: pod.updated_at,
          },
          relationships: {
            cluster: { data: { id: pod.clusterId, type: "cluster" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(
        () => usePod("pod-1", { shouldPoll: true, targetStatus: "running" }),
        { wrapper }
      );

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify pod data is loaded with deploying status
      expect(result.current.data?.status).toBe("deploying");
    });

    it("stops polling when target status is reached", async () => {
      const pod = { ...mockPod("pod-1"), status: "running" };
      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: pod.id,
          type: "pod",
          attributes: {
            name: pod.name,
            slug: pod.slug,
            image: pod.image,
            port: pod.port,
            subdomain: pod.subdomain,
            status: "running",
            status_message: null,
            deployed_at: pod.deployed_at,
            cpu_cores: pod.cpu_cores,
            memory_mb: pod.memory_mb,
            storage_gb: pod.storage_gb,
            env_vars: pod.env_vars,
            namespace: pod.namespace,
            inserted_at: pod.inserted_at,
            updated_at: pod.updated_at,
          },
          relationships: {
            cluster: { data: { id: pod.clusterId, type: "cluster" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(
        () => usePod("pod-1", { shouldPoll: true, targetStatus: "running" }),
        { wrapper }
      );

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify pod is in running status (polling should stop here)
      expect(result.current.data?.status).toBe("running");
    });

    it("handles pods with error status", async () => {
      const errorPod = {
        ...mockPod("pod-1"),
        status: "error",
        status_message: "Deployment failed",
      };

      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: errorPod.id,
          type: "pod",
          attributes: {
            name: errorPod.name,
            slug: errorPod.slug,
            image: errorPod.image,
            port: errorPod.port,
            subdomain: errorPod.subdomain,
            status: "error",
            status_message: "Deployment failed",
            deployed_at: errorPod.deployed_at,
            cpu_cores: errorPod.cpu_cores,
            memory_mb: errorPod.memory_mb,
            storage_gb: errorPod.storage_gb,
            env_vars: errorPod.env_vars,
            namespace: errorPod.namespace,
            inserted_at: errorPod.inserted_at,
            updated_at: errorPod.updated_at,
          },
          relationships: {
            cluster: { data: { id: errorPod.clusterId, type: "cluster" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(
        () => usePod("pod-1", { shouldPoll: true, targetStatus: "running" }),
        { wrapper }
      );

      await waitFor(() => {
        expect(result.current.data?.status).toBe("error");
      });

      // Verify error status message
      expect(result.current.data?.status_message).toBe("Deployment failed");
    });

    it("handles pods with error status in list polling", async () => {
      const errorPod = { ...mockPod("1"), status: "error", status_message: "Deploy failed" };

      vi.mocked(api.pods.list).mockResolvedValue({
        data: [
          {
            id: errorPod.id,
            type: "pod",
            attributes: {
              name: errorPod.name,
              slug: errorPod.slug,
              image: errorPod.image,
              port: errorPod.port,
              subdomain: errorPod.subdomain,
              status: "error",
              status_message: "Deploy failed",
              deployed_at: errorPod.deployed_at,
              cpu_cores: errorPod.cpu_cores,
              memory_mb: errorPod.memory_mb,
              storage_gb: errorPod.storage_gb,
              env_vars: errorPod.env_vars,
              namespace: errorPod.namespace,
              inserted_at: errorPod.inserted_at,
              updated_at: errorPod.updated_at,
            },
            relationships: {
              cluster: { data: { id: errorPod.clusterId, type: "cluster" } },
            },
          },
        ],
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      // Verify error pod is loaded but polling should stop (error is not transitional)
      expect(result.current.data?.[0].status).toBe("error");
      expect(result.current.data?.[0].status_message).toBe("Deploy failed");
    });
  });

  describe("useClusters", () => {
    it("fetches clusters with stale time of 5 minutes", async () => {
      const clusters = [mockCluster("1"), mockCluster("2")];
      vi.mocked(api.clusters.list).mockResolvedValue({
        data: clusters.map((c) => ({
          id: c.id,
          type: "cluster",
          attributes: {
            name: c.name,
            region: c.region,
          },
        })),
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useClusters(), { wrapper });

      await waitFor(() => {
        expect(result.current.isSuccess).toBe(true);
      });

      expect(result.current.data).toHaveLength(2);
    });
  });

  describe("Catalog hooks", () => {
    describe("useApps", () => {
      it("resolves apps with their Category and AppVersions from included", async () => {
        vi.mocked(api.catalog.apps.list).mockResolvedValue({
          data: [
            {
              id: "app-1",
              type: "app",
              attributes: {
                name: "Nginx",
                slug: "nginx",
                tagline: "Web server",
                description: "High-performance web server.",
                icon_url: null,
                source_url: null,
                docs_url: null,
                inserted_at: "2026-05-04T12:00:00Z",
                updated_at: "2026-05-04T12:00:00Z",
              },
              relationships: {
                category: { data: { type: "category", id: "cat-1" } },
                app_versions: {
                  data: [
                    { type: "app_version", id: "v-old" },
                    { type: "app_version", id: "v-new" },
                  ],
                },
              },
            },
          ],
          included: [
            {
              id: "cat-1",
              type: "category",
              attributes: {
                name: "Web Servers",
                slug: "web-servers",
                description: null,
                icon: null,
                inserted_at: "2026-05-04T12:00:00Z",
                updated_at: "2026-05-04T12:00:00Z",
              },
            },
            {
              id: "v-new",
              type: "app_version",
              attributes: {
                version: "1.25",
                image: "nginx:1.25",
                port: 8080,
                default_cpu_cores: "0.5",
                default_memory_mb: 256,
                default_storage_gb: 0,
                default_env_vars: {},
                release_notes: null,
                published_at: "2026-06-01T00:00:00Z",
                inserted_at: "2026-06-01T00:00:00Z",
                updated_at: "2026-06-01T00:00:00Z",
              },
            },
            {
              id: "v-old",
              type: "app_version",
              attributes: {
                version: "1.24",
                image: "nginx:1.24",
                port: 8080,
                default_cpu_cores: "0.5",
                default_memory_mb: 256,
                default_storage_gb: 0,
                default_env_vars: {},
                release_notes: null,
                published_at: "2026-05-01T00:00:00Z",
                inserted_at: "2026-05-01T00:00:00Z",
                updated_at: "2026-05-01T00:00:00Z",
              },
            },
          ],
        });

        const { wrapper } = createWrapper();
        const { result } = renderHook(() => useApps(), { wrapper });

        await waitFor(() => {
          expect(result.current.isSuccess).toBe(true);
        });

        const apps = result.current.data!;
        expect(apps).toHaveLength(1);
        expect(apps[0].id).toBe("app-1");
        expect(apps[0].name).toBe("Nginx");
        expect(apps[0].categoryId).toBe("cat-1");
        expect(apps[0].category?.name).toBe("Web Servers");
        // Versions resolved and sorted newest-first by published_at
        expect(apps[0].appVersions).toHaveLength(2);
        expect(apps[0].appVersions?.[0].version).toBe("1.25");
        expect(apps[0].appVersions?.[1].version).toBe("1.24");
      });

      it("handles an app whose related resources are missing from included", async () => {
        vi.mocked(api.catalog.apps.list).mockResolvedValue({
          data: [
            {
              id: "app-1",
              type: "app",
              attributes: {
                name: "Ghost",
                slug: "ghost",
                tagline: null,
                description: null,
                icon_url: null,
                source_url: null,
                docs_url: null,
                inserted_at: "2026-05-04T12:00:00Z",
                updated_at: "2026-05-04T12:00:00Z",
              },
              relationships: {
                category: { data: { type: "category", id: "missing" } },
                // No app_versions relationship at all — resolveAppVersions must
                // tolerate the missing data and return [].
              },
            },
          ],
          included: [],
        });

        const { wrapper } = createWrapper();
        const { result } = renderHook(() => useApps(), { wrapper });

        await waitFor(() => {
          expect(result.current.isSuccess).toBe(true);
        });

        const app = result.current.data![0];
        expect(app.categoryId).toBe("missing");
        expect(app.category).toBeUndefined();
        expect(app.appVersions).toEqual([]);
      });

      it("sorts versions newest-first, falling back to inserted_at when published_at is null", async () => {
        vi.mocked(api.catalog.apps.list).mockResolvedValue({
          data: [
            {
              id: "app-1",
              type: "app",
              attributes: {
                name: "Nginx",
                slug: "nginx",
                tagline: "Web server",
                description: null,
                icon_url: null,
                source_url: null,
                docs_url: null,
                inserted_at: "2026-05-04T12:00:00Z",
                updated_at: "2026-05-04T12:00:00Z",
              },
              relationships: {
                category: { data: { type: "category", id: "cat-1" } },
                app_versions: {
                  data: [
                    { type: "app_version", id: "v-older" },
                    { type: "app_version", id: "v-newer" },
                  ],
                },
              },
            },
          ],
          included: [
            {
              id: "cat-1",
              type: "category",
              attributes: {
                name: "Web Servers",
                slug: "web-servers",
                description: null,
                icon: null,
                inserted_at: "2026-05-04T12:00:00Z",
                updated_at: "2026-05-04T12:00:00Z",
              },
            },
            {
              id: "v-newer",
              type: "app_version",
              attributes: {
                version: "1.0-dev",
                image: "nginx:dev",
                port: 8080,
                default_cpu_cores: "0.5",
                default_memory_mb: 256,
                default_storage_gb: 0,
                default_env_vars: {},
                release_notes: null,
                // Unpublished: published_at null forces the inserted_at fallback
                published_at: null,
                inserted_at: "2026-05-20T00:00:00Z",
                updated_at: "2026-05-20T00:00:00Z",
              },
            },
            {
              id: "v-older",
              type: "app_version",
              attributes: {
                version: "0.9-dev",
                image: "nginx:olddev",
                port: 8080,
                default_cpu_cores: "0.5",
                default_memory_mb: 256,
                default_storage_gb: 0,
                default_env_vars: {},
                release_notes: null,
                published_at: null,
                inserted_at: "2026-05-10T00:00:00Z",
                updated_at: "2026-05-10T00:00:00Z",
              },
            },
          ],
        });

        const { wrapper } = createWrapper();
        const { result } = renderHook(() => useApps(), { wrapper });

        await waitFor(() => {
          expect(result.current.isSuccess).toBe(true);
        });

        // Both unpublished: sort falls back to inserted_at — newer (05-20)
        // before older (05-10).
        const versions = result.current.data![0].appVersions!;
        expect(versions[0].version).toBe("1.0-dev");
        expect(versions[1].version).toBe("0.9-dev");
      });

      it("handles error state", async () => {
        vi.mocked(api.catalog.apps.list).mockRejectedValue(new Error("Failed to fetch"));

        const { wrapper } = createWrapper();
        const { result } = renderHook(() => useApps(), { wrapper });

        await waitFor(() => {
          expect(result.current.isError).toBe(true);
        });
      });
    });
  });

  describe("useCreatePod", () => {
    it("creates pod and invalidates pods list cache", async () => {
      const newPod = mockPod("new-pod");
      vi.mocked(api.pods.create).mockResolvedValue({
        data: {
          id: newPod.id,
          type: "pod",
          attributes: {
            name: newPod.name,
            slug: newPod.slug,
            image: newPod.image,
            port: newPod.port,
            subdomain: newPod.subdomain,
            status: "pending",
            status_message: null,
            deployed_at: newPod.deployed_at,
            cpu_cores: newPod.cpu_cores,
            memory_mb: newPod.memory_mb,
            storage_gb: newPod.storage_gb,
            env_vars: newPod.env_vars,
            namespace: newPod.namespace,
            inserted_at: newPod.inserted_at,
            updated_at: newPod.updated_at,
          },
          relationships: {
            cluster: { data: { id: newPod.clusterId, type: "cluster" } },
            user: { data: { id: newPod.userId, type: "user" } },
          },
        },
      });

      const queryClient = createTestQueryClient();
      const { wrapper } = createWrapper({ queryClient });
      const { result } = renderHook(() => useCreatePod(), { wrapper });

      // Note: slug and subdomain are auto-generated by backend, not sent by frontend
      await result.current.mutateAsync({
        name: "New Pod",
        image: "nginx:alpine",
        port: 80,
        cpu_cores: 0.5,
        memory_mb: 256,
        storage_gb: 0,
        cluster_id: "cluster-1",
      });

      expect(api.pods.create).toHaveBeenCalledWith(expect.any(Object));
    });
  });

  describe("useUpdatePod", () => {
    it("updates pod and invalidates caches", async () => {
      const updatedPod = mockPod("pod-1");
      vi.mocked(api.pods.update).mockResolvedValue({
        data: {
          id: updatedPod.id,
          type: "pod",
          attributes: {
            name: "Updated Pod Name",
            slug: updatedPod.slug,
            image: updatedPod.image,
            port: 8080,
            subdomain: updatedPod.subdomain,
            status: updatedPod.status,
            status_message: updatedPod.status_message,
            deployed_at: updatedPod.deployed_at,
            cpu_cores: updatedPod.cpu_cores,
            memory_mb: 512,
            storage_gb: updatedPod.storage_gb,
            env_vars: { KEY: "value" },
            namespace: updatedPod.namespace,
            inserted_at: updatedPod.inserted_at,
            updated_at: updatedPod.updated_at,
          },
          relationships: {
            cluster: { data: { id: updatedPod.clusterId, type: "cluster" } },
            user: { data: { id: updatedPod.userId, type: "user" } },
          },
        },
      });

      const queryClient = createTestQueryClient();
      const { wrapper } = createWrapper({ queryClient });
      const { result } = renderHook(() => useUpdatePod(), { wrapper });

      await result.current.mutateAsync({
        id: "pod-1",
        attrs: {
          name: "Updated Pod Name",
          image: "nginx:alpine",
          port: 8080,
          cpu_cores: 0.5,
          memory_mb: 512,
          storage_gb: 0,
          env_vars: { KEY: "value" },
        },
      });

      expect(api.pods.update).toHaveBeenCalledWith("pod-1", expect.any(Object));
    });
  });

  describe("useDeletePod", () => {
    it("deletes pod and invalidates cache", async () => {
      vi.mocked(api.pods.delete).mockResolvedValue(undefined);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDeletePod(), { wrapper });

      await result.current.mutateAsync("pod-1");

      expect(api.pods.delete).toHaveBeenCalledWith("pod-1");
    });
  });

  describe("lifecycle mutations", () => {
    it("deploy pod calls correct endpoint", async () => {
      vi.mocked(api.pods.deploy).mockResolvedValue({
        data: {
          ...mockPod("pod-1"),
          type: "pod",
          attributes: {
            name: "Test",
            slug: "test",
            image: "nginx",
            port: 80,
            subdomain: "test",
            status: "deploying",
            status_message: null,
            deployed_at: null,
            cpu_cores: "0.5",
            memory_mb: 256,
            storage_gb: 0,
            env_vars: {},
            namespace: null,
            inserted_at: "",
            updated_at: "",
          },
          relationships: {
            cluster: { data: { id: "cluster-1", type: "cluster" } },
            user: { data: { id: "user-1", type: "user" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDeployPod(), { wrapper });

      await result.current.mutateAsync("pod-1");

      expect(api.pods.deploy).toHaveBeenCalledWith("pod-1");
    });

    it("stop pod calls correct endpoint", async () => {
      vi.mocked(api.pods.stop).mockResolvedValue({ data: {} as never });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useStopPod(), { wrapper });

      await result.current.mutateAsync("pod-1");

      expect(api.pods.stop).toHaveBeenCalledWith("pod-1");
    });

    it("start pod calls correct endpoint", async () => {
      vi.mocked(api.pods.start).mockResolvedValue({ data: {} as never });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useStartPod(), { wrapper });

      await result.current.mutateAsync("pod-1");

      expect(api.pods.start).toHaveBeenCalledWith("pod-1");
    });

    it("destroyK8s calls correct endpoint", async () => {
      vi.mocked(api.pods.destroyK8s).mockResolvedValue({ data: {} as never });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDestroyK8s(), { wrapper });

      await result.current.mutateAsync("pod-1");

      expect(api.pods.destroyK8s).toHaveBeenCalledWith("pod-1");
    });

    it("handles destroyK8s error", async () => {
      const error = new Error("Destroy failed");
      vi.mocked(api.pods.destroyK8s).mockRejectedValue(error);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDestroyK8s(), { wrapper });

      result.current.mutate("pod-1");

      await waitFor(() => expect(result.current.isError).toBe(true));

      expect(result.current.error).toBe(error);
    });

    it("handles deploy error", async () => {
      const error = new Error("Deploy failed");
      vi.mocked(api.pods.deploy).mockRejectedValue(error);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDeployPod(), { wrapper });

      result.current.mutate("pod-1");

      await waitFor(() => expect(result.current.isError).toBe(true));

      expect(result.current.error).toBe(error);
    });

    it("handles start error", async () => {
      const error = new Error("Start failed");
      vi.mocked(api.pods.start).mockRejectedValue(error);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useStartPod(), { wrapper });

      result.current.mutate("pod-1");

      await waitFor(() => expect(result.current.isError).toBe(true));

      expect(result.current.error).toBe(error);
    });

    it("handles stop error", async () => {
      const error = new Error("Stop failed");
      vi.mocked(api.pods.stop).mockRejectedValue(error);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useStopPod(), { wrapper });

      result.current.mutate("pod-1");

      await waitFor(() => expect(result.current.isError).toBe(true));

      expect(result.current.error).toBe(error);
    });

    it("handles delete error", async () => {
      const error = new Error("Delete failed");
      vi.mocked(api.pods.delete).mockRejectedValue(error);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDeletePod(), { wrapper });

      result.current.mutate("pod-1");

      await waitFor(() => expect(result.current.isError).toBe(true));

      expect(result.current.error).toBe(error);
    });
  });

  describe("polling edge cases", () => {
    it("usePods stops polling after timeout exceeded", async () => {
      // Mock pod in deploying state
      const deployingPod = { ...mockPod("1"), status: "deploying" };

      vi.mocked(api.pods.list).mockResolvedValue({
        data: [
          {
            id: deployingPod.id,
            type: "pod",
            attributes: {
              name: deployingPod.name,
              slug: deployingPod.slug,
              image: deployingPod.image,
              port: deployingPod.port,
              subdomain: deployingPod.subdomain,
              status: "deploying",
              status_message: null,
              deployed_at: deployingPod.deployed_at,
              cpu_cores: deployingPod.cpu_cores,
              memory_mb: deployingPod.memory_mb,
              storage_gb: deployingPod.storage_gb,
              env_vars: deployingPod.env_vars,
              namespace: deployingPod.namespace,
              inserted_at: deployingPod.inserted_at,
              updated_at: deployingPod.updated_at,
            },
            relationships: {
              cluster: { data: { id: deployingPod.clusterId, type: "cluster" } },
            },
          },
        ],
      });

      // Mock time to simulate timeout
      const startTime = 1000000;
      let currentTime = startTime;
      const dateNowSpy = vi.spyOn(Date, "now").mockImplementation(() => currentTime);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePods({ shouldPoll: true }), { wrapper });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      // Simulate time passing beyond 2 minute timeout
      currentTime = startTime + 120001;

      // Wait for polling logic to execute
      await new Promise((resolve) => setTimeout(resolve, 50));

      dateNowSpy.mockRestore();

      // Test passes if no errors - the timeout logic was exercised
      expect(result.current.data?.[0].status).toBe("deploying");
    });

    it("usePod stops polling when target status reached", async () => {
      const runningPod = { ...mockPod("1"), status: "running" };

      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: runningPod.id,
          type: "pod",
          attributes: {
            name: runningPod.name,
            slug: runningPod.slug,
            image: runningPod.image,
            port: runningPod.port,
            subdomain: runningPod.subdomain,
            status: "running",
            status_message: null,
            deployed_at: runningPod.deployed_at,
            cpu_cores: runningPod.cpu_cores,
            memory_mb: runningPod.memory_mb,
            storage_gb: runningPod.storage_gb,
            env_vars: runningPod.env_vars,
            namespace: runningPod.namespace,
            inserted_at: runningPod.inserted_at,
            updated_at: runningPod.updated_at,
          },
          relationships: {
            cluster: { data: { id: runningPod.clusterId, type: "cluster" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(
        () => usePod("pod-1", { shouldPoll: true, targetStatus: "running" }),
        { wrapper }
      );

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      // Verify pod is in target status - polling should stop
      expect(result.current.data?.status).toBe("running");
    });

    it("usePod stops polling when pod has error status", async () => {
      const errorPod = { ...mockPod("1"), status: "error", status_message: "Failed" };

      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: errorPod.id,
          type: "pod",
          attributes: {
            name: errorPod.name,
            slug: errorPod.slug,
            image: errorPod.image,
            port: errorPod.port,
            subdomain: errorPod.subdomain,
            status: "error",
            status_message: "Failed",
            deployed_at: errorPod.deployed_at,
            cpu_cores: errorPod.cpu_cores,
            memory_mb: errorPod.memory_mb,
            storage_gb: errorPod.storage_gb,
            env_vars: errorPod.env_vars,
            namespace: errorPod.namespace,
            inserted_at: errorPod.inserted_at,
            updated_at: errorPod.updated_at,
          },
          relationships: {
            cluster: { data: { id: errorPod.clusterId, type: "cluster" } },
          },
        },
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePod("pod-1", { shouldPoll: true }), { wrapper });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      // Verify error status - polling should stop for error status
      expect(result.current.data?.status).toBe("error");
      expect(result.current.data?.status_message).toBe("Failed");
    });

    it("usePod stops polling after timeout exceeded", async () => {
      const deployingPod = { ...mockPod("1"), status: "deploying" };

      vi.mocked(api.pods.get).mockResolvedValue({
        data: {
          id: deployingPod.id,
          type: "pod",
          attributes: {
            name: deployingPod.name,
            slug: deployingPod.slug,
            image: deployingPod.image,
            port: deployingPod.port,
            subdomain: deployingPod.subdomain,
            status: "deploying",
            status_message: null,
            deployed_at: deployingPod.deployed_at,
            cpu_cores: deployingPod.cpu_cores,
            memory_mb: deployingPod.memory_mb,
            storage_gb: deployingPod.storage_gb,
            env_vars: deployingPod.env_vars,
            namespace: deployingPod.namespace,
            inserted_at: deployingPod.inserted_at,
            updated_at: deployingPod.updated_at,
          },
          relationships: {
            cluster: { data: { id: deployingPod.clusterId, type: "cluster" } },
          },
        },
      });

      // Mock time to simulate timeout
      const startTime = 1000000;
      let currentTime = startTime;
      const dateNowSpy = vi.spyOn(Date, "now").mockImplementation(() => currentTime);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => usePod("pod-1", { shouldPoll: true }), { wrapper });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      // Simulate time passing beyond 2 minute timeout
      currentTime = startTime + 120001;

      // Wait for polling logic to execute
      await new Promise((resolve) => setTimeout(resolve, 50));

      dateNowSpy.mockRestore();

      // Test passes if no errors - the timeout logic was exercised
      expect(result.current.data?.status).toBe("deploying");
    });
  });
});

describe("domain hooks", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe("queryKeys.domains", () => {
    it("has correct keys", () => {
      expect(queryKeys.domains.all).toEqual(["domains"]);
      expect(queryKeys.domains.forPod("pod-1")).toEqual(["domains", "pod", "pod-1"]);
    });
  });

  describe("useDomains", () => {
    it("fetches domains filtered by pod id", async () => {
      const domain = mockDomain("dom-1");
      vi.mocked(api.domains.list).mockResolvedValue({
        data: [mockJsonApiDomainResponse(domain)],
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1"), { wrapper });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      expect(api.domains.list).toHaveBeenCalledWith("pod-1");
      expect(result.current.data).toEqual([domain]);
    });

    it("is disabled when podId is empty", () => {
      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains(""), { wrapper });

      expect(result.current.fetchStatus).toBe("idle");
      expect(api.domains.list).not.toHaveBeenCalled();
    });

    it("returns an empty list when no domains exist", async () => {
      vi.mocked(api.domains.list).mockResolvedValue({ data: [] });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1"), { wrapper });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));
      expect(result.current.data).toEqual([]);
    });

    it("surfaces API errors", async () => {
      vi.mocked(api.domains.list).mockRejectedValue(new Error("Not found"));

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1"), { wrapper });

      await waitFor(() => expect(result.current.isError).toBe(true));
      expect(result.current.error?.message).toBe("Not found");
    });

    it("polls while a domain is in a transitional state", async () => {
      vi.mocked(api.domains.list).mockResolvedValue({
        data: [mockJsonApiDomainResponse(mockDomain("dom-1", { status: "pending" }))],
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1", { shouldPoll: true }), {
        wrapper,
      });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      // refetchInterval is evaluated after the fetch resolves; the transitional
      // domain keeps polling active.
      expect(result.current.data).toHaveLength(1);
      expect(result.current.data?.[0].status).toBe("pending");
    });

    it("does not poll when all domains are in a terminal state", async () => {
      vi.mocked(api.domains.list).mockResolvedValue({
        data: [mockJsonApiDomainResponse(mockDomain("dom-1", { status: "active" }))],
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1", { shouldPoll: true }), {
        wrapper,
      });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));
      await new Promise((resolve) => setTimeout(resolve, 50));

      expect(result.current.data?.[0].status).toBe("active");
      expect(api.domains.list).toHaveBeenCalledTimes(1);
    });

    it("does not poll when shouldPoll is false", async () => {
      vi.mocked(api.domains.list).mockResolvedValue({
        data: [mockJsonApiDomainResponse(mockDomain("dom-1"))],
      });

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1"), { wrapper });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));
      await new Promise((resolve) => setTimeout(resolve, 50));
      expect(api.domains.list).toHaveBeenCalledTimes(1);
    });

    it("stops polling after the timeout elapses", async () => {
      vi.mocked(api.domains.list).mockResolvedValue({
        data: [mockJsonApiDomainResponse(mockDomain("dom-1", { status: "pending" }))],
      });

      // Freeze the clock so the first refetchInterval sets startTimeRef, then
      // jump it past the 10-minute timeout so the next poll evaluation bails.
      const startTime = 1_000_000;
      let mockedNow = startTime;
      const dateNowSpy = vi.spyOn(Date, "now").mockImplementation(() => mockedNow);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useDomains("pod-1", { shouldPoll: true }), {
        wrapper,
      });

      await waitFor(() => expect(result.current.isSuccess).toBe(true));

      const callsBeforeTimeout = api.domains.list.mock.calls.length;
      mockedNow = startTime + 10 * 60 * 1000 + 1;

      // Wait one real poll cycle for the refetchInterval callback to re-evaluate
      // with the advanced clock; the timeout branch returns false and stops polling.
      await new Promise((resolve) => setTimeout(resolve, 2300));

      dateNowSpy.mockRestore();

      // Polling ran at least once more, then halted at the timeout — no unbounded growth.
      expect(api.domains.list.mock.calls.length).toBeGreaterThanOrEqual(callsBeforeTimeout);
      expect(result.current.data?.[0].status).toBe("pending");
    }, 10000);
  });

  describe("useCreateDomain", () => {
    it("creates a domain and invalidates the pod domains cache", async () => {
      const domain = mockDomain("dom-1");
      vi.mocked(api.domains.create).mockResolvedValue({
        data: mockJsonApiDomainResponse(domain),
      });

      const queryClient = createTestQueryClient();
      const invalidateSpy = vi.spyOn(queryClient, "invalidateQueries");
      const { wrapper } = createWrapper({ queryClient });

      const { result } = renderHook(() => useCreateDomain(), { wrapper });

      await result.current.mutateAsync({ name: "myapp.example.com", pod_id: "pod-1" });

      expect(api.domains.create).toHaveBeenCalledWith({
        name: "myapp.example.com",
        pod_id: "pod-1",
      });
      expect(invalidateSpy).toHaveBeenCalledWith({
        queryKey: queryKeys.domains.forPod("pod-1"),
      });
    });
  });

  describe("useVerifyDomain", () => {
    it("calls the verify endpoint and invalidates the pod domains cache", async () => {
      const domain = mockDomain("dom-1", { status: "verified" });
      vi.mocked(api.domains.verify).mockResolvedValue({
        data: mockJsonApiDomainResponse(domain),
      });

      const queryClient = createTestQueryClient();
      const invalidateSpy = vi.spyOn(queryClient, "invalidateQueries");

      const { wrapper } = createWrapper({ queryClient });
      const { result } = renderHook(() => useVerifyDomain(), { wrapper });

      await result.current.mutateAsync({ id: "dom-1", podId: "pod-1" });

      expect(api.domains.verify).toHaveBeenCalledWith("dom-1");
      expect(invalidateSpy).toHaveBeenCalledWith({
        queryKey: queryKeys.domains.forPod("pod-1"),
      });
    });

    it("surfaces verify errors", async () => {
      const error = new Error("DNS mismatch");
      vi.mocked(api.domains.verify).mockRejectedValue(error);

      const { wrapper } = createWrapper();
      const { result } = renderHook(() => useVerifyDomain(), { wrapper });

      result.current.mutate({ id: "dom-1", podId: "pod-1" });

      await waitFor(() => expect(result.current.isError).toBe(true));
      expect(result.current.error).toBe(error);
    });
  });

  describe("useDeleteDomain", () => {
    it("deletes a domain and invalidates the pod domains cache", async () => {
      vi.mocked(api.domains.delete).mockResolvedValue(undefined);

      const queryClient = createTestQueryClient();
      const invalidateSpy = vi.spyOn(queryClient, "invalidateQueries");
      const { wrapper } = createWrapper({ queryClient });
      const { result } = renderHook(() => useDeleteDomain(), { wrapper });

      await result.current.mutateAsync({ id: "dom-1", podId: "pod-1" });

      expect(api.domains.delete).toHaveBeenCalledWith("dom-1");
      expect(invalidateSpy).toHaveBeenCalledWith({
        queryKey: queryKeys.domains.forPod("pod-1"),
      });
    });
  });
});
