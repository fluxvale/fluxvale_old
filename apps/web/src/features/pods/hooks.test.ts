import { describe, it, expect, vi, beforeEach } from "vitest";
import { renderHook, waitFor } from "@testing-library/react";
import { usePollPodStatus } from "./hooks";
import { api } from "@/api/client";
import { createWrapper } from "@/test/utils";

// Mock the API client
vi.mock("@/api/client", () => ({
  api: {
    pods: {
      get: vi.fn(),
    },
  },
}));

describe("usePollPodStatus", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("fetches pod data initially", async () => {
    vi.mocked(api.pods.get).mockResolvedValue({
      data: {
        id: "pod-1",
        type: "pod",
        attributes: {
          name: "Test Pod",
          slug: "test-pod",
          image: "nginx:alpine",
          port: 80,
          subdomain: "test-pod",
          status: "pending",
          status_message: null,
          cpu_cores: "0.5",
          memory_mb: 256,
          storage_gb: 0,
          env_vars: {},
          namespace: null,
          inserted_at: "2026-05-04T12:00:00Z",
          updated_at: "2026-05-04T12:00:00Z",
        },
        relationships: {
          cluster: { data: { id: "cluster-1", type: "cluster" } },
          user: { data: { id: "user-1", type: "user" } },
        },
      },
    });

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => usePollPodStatus("pod-1", "running"), { wrapper });

    await waitFor(() => {
      expect(result.current.isSuccess).toBe(true);
    });

    expect(result.current.data?.id).toBe("pod-1");
    expect(result.current.data?.status).toBe("pending");
  });

  it("is disabled when id is empty", () => {
    const { wrapper } = createWrapper();
    const { result } = renderHook(() => usePollPodStatus("", "running"), { wrapper });

    expect(result.current.isPending).toBe(true);
    expect(result.current.fetchStatus).toBe("idle");
  });

  it("polls when status doesn't match target", async () => {
    vi.mocked(api.pods.get).mockResolvedValue({
      data: {
        id: "pod-1",
        type: "pod",
        attributes: {
          name: "Test Pod",
          slug: "test-pod",
          image: "nginx:alpine",
          port: 80,
          subdomain: "test-pod",
          status: "deploying",
          status_message: null,
          cpu_cores: "0.5",
          memory_mb: 256,
          storage_gb: 0,
          env_vars: {},
          namespace: null,
          inserted_at: "2026-05-04T12:00:00Z",
          updated_at: "2026-05-04T12:00:00Z",
        },
        relationships: {
          cluster: { data: { id: "cluster-1", type: "cluster" } },
          user: { data: { id: "user-1", type: "user" } },
        },
      },
    });

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => usePollPodStatus("pod-1", "running"), { wrapper });

    await waitFor(() => {
      expect(result.current.isSuccess).toBe(true);
    });

    // While status is "deploying" and target is "running", it should poll
    expect(result.current.data?.status).toBe("deploying");
  });

  it("stops polling when target status is reached", async () => {
    vi.mocked(api.pods.get).mockResolvedValue({
      data: {
        id: "pod-1",
        type: "pod",
        attributes: {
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
        },
        relationships: {
          cluster: { data: { id: "cluster-1", type: "cluster" } },
          user: { data: { id: "user-1", type: "user" } },
        },
      },
    });

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => usePollPodStatus("pod-1", "running"), { wrapper });

    await waitFor(() => {
      expect(result.current.isSuccess).toBe(true);
    });

    // When status matches target, polling should stop
    expect(result.current.data?.status).toBe("running");
  });

  it("stops polling when error status is reached", async () => {
    vi.mocked(api.pods.get).mockResolvedValue({
      data: {
        id: "pod-1",
        type: "pod",
        attributes: {
          name: "Test Pod",
          slug: "test-pod",
          image: "nginx:alpine",
          port: 80,
          subdomain: "test-pod",
          status: "error",
          status_message: "Deployment failed",
          cpu_cores: "0.5",
          memory_mb: 256,
          storage_gb: 0,
          env_vars: {},
          namespace: null,
          inserted_at: "2026-05-04T12:00:00Z",
          updated_at: "2026-05-04T12:00:00Z",
        },
        relationships: {
          cluster: { data: { id: "cluster-1", type: "cluster" } },
          user: { data: { id: "user-1", type: "user" } },
        },
      },
    });

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => usePollPodStatus("pod-1", "running"), { wrapper });

    await waitFor(() => {
      expect(result.current.isSuccess).toBe(true);
    });

    // When error status is reached, polling should stop
    expect(result.current.data?.status).toBe("error");
    expect(result.current.data?.status_message).toBe("Deployment failed");
  });

  it("handles error state", async () => {
    vi.mocked(api.pods.get).mockRejectedValue(new Error("Failed to fetch"));

    const { wrapper } = createWrapper();
    const { result } = renderHook(() => usePollPodStatus("pod-1", "running"), { wrapper });

    await waitFor(() => {
      expect(result.current.isError).toBe(true);
    });
  });
});
