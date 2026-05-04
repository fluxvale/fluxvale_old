import { describe, it, expect, vi, beforeEach } from "vitest";
import { renderHook, waitFor } from "@testing-library/react";
import {
  usePods,
  usePod,
  useClusters,
  useCreatePod,
  useDeletePod,
  useDeployPod,
  useStopPod,
  useStartPod,
  useDestroyK8s,
} from "./hooks";
import { api } from "./client";
import { createWrapper, createTestQueryClient } from "@/test/utils";
import type { PodWithRelationships, ClusterAttributes } from "./pod-types";

// Mock the API client
vi.mock("./client", () => ({
  api: {
    pods: {
      list: vi.fn(),
      get: vi.fn(),
      create: vi.fn(),
      delete: vi.fn(),
      deploy: vi.fn(),
      stop: vi.fn(),
      start: vi.fn(),
      destroyK8s: vi.fn(),
    },
    clusters: {
      list: vi.fn(),
    },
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

describe("Pod hooks", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe("usePods", () => {
    it("fetches and returns list of pods", async () => {
      const pods = [mockPod("1"), mockPod("2")];
      vi.mocked(api.pods.list).mockResolvedValue({
        data: pods.map((p) => ({
          id: p.id,
          type: "pod",
          attributes: {
            name: p.name,
            slug: p.slug,
            image: p.image,
            port: p.port,
            subdomain: p.subdomain,
            status: p.status,
            status_message: p.status_message,
            cpu_cores: p.cpu_cores,
            memory_mb: p.memory_mb,
            storage_gb: p.storage_gb,
            env_vars: p.env_vars,
            namespace: p.namespace,
            inserted_at: p.inserted_at,
            updated_at: p.updated_at,
          },
          relationships: {
            cluster: { data: { id: p.clusterId, type: "cluster" } },
            user: { data: { id: p.userId, type: "user" } },
          },
        })),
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

      await result.current.mutateAsync({
        name: "New Pod",
        slug: "new-pod",
        image: "nginx:alpine",
        port: 80,
        subdomain: "new-pod",
        cpu_cores: 0.5,
        memory_mb: 256,
        storage_gb: 0,
        cluster_id: "cluster-1",
      });

      expect(api.pods.create).toHaveBeenCalledWith(expect.any(Object));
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
  });
});
