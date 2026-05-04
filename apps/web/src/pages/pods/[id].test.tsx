import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import { MemoryRouter, Routes, Route } from "react-router-dom";
import { PodDetailPage } from "./[id]";
import * as hooks from "@/api/hooks";
import * as auth from "@/features/auth";
import { createWrapper } from "@/test/utils";

// Mock the hooks
vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    usePod: vi.fn(),
    useClusters: vi.fn(),
    useLogout: vi.fn(),
  };
});

vi.mock("@/features/auth", async () => {
  const actual = await vi.importActual<typeof import("@/features/auth")>("@/features/auth");
  return {
    ...actual,
    useRequireAuth: vi.fn(),
  };
});

const mockPod = {
  id: "pod-1",
  name: "Test Pod",
  slug: "test-pod",
  image: "nginx:alpine",
  port: 80,
  subdomain: "test-pod",
  status: "running" as const,
  status_message: null,
  cpu_cores: "0.5",
  memory_mb: 256,
  storage_gb: 0,
  env_vars: { KEY: "value" },
  namespace: "app-pod-1",
  inserted_at: "2026-05-04T12:00:00Z",
  updated_at: "2026-05-04T12:00:00Z",
  clusterId: "cluster-1",
  userId: "user-1",
};

const mockCluster = {
  id: "cluster-1",
  name: "Local Cluster",
  region: "local",
};

const mockUser = {
  id: "user-1",
  email: "test@example.com",
  confirmed_at: "2026-05-04T12:00:00Z",
  last_sign_in_at: "2026-05-04T12:00:00Z",
};

describe("PodDetailPage", () => {
  beforeEach(() => {
    vi.clearAllMocks();

    vi.mocked(auth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
      isError: false,
      error: null,
    });

    vi.mocked(hooks.useLogout).mockReturnValue({
      mutate: vi.fn(),
      mutateAsync: vi.fn(),
      isPending: false,
    } as unknown as ReturnType<typeof hooks.useLogout>);

    vi.mocked(hooks.useClusters).mockReturnValue({
      data: [mockCluster],
    } as unknown as ReturnType<typeof hooks.useClusters>);
  });

  it("renders loading state", () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: undefined,
      isLoading: true,
    } as unknown as ReturnType<typeof hooks.usePod>);

    const { wrapper } = createWrapper();
    render(
      <MemoryRouter initialEntries={["/pods/pod-1"]}>
        <Routes>
          <Route path="/pods/:id" element={<PodDetailPage />} />
        </Routes>
      </MemoryRouter>,
      { wrapper }
    );

    expect(document.querySelector(".animate-spin")).toBeInTheDocument();
  });

  it("renders pod details when loaded", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: mockPod,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePod>);

    const { wrapper } = createWrapper();
    render(
      <MemoryRouter initialEntries={["/pods/pod-1"]}>
        <Routes>
          <Route path="/pods/:id" element={<PodDetailPage />} />
        </Routes>
      </MemoryRouter>,
      { wrapper }
    );

    await waitFor(() => {
      expect(screen.getByText("Test Pod")).toBeInTheDocument();
      expect(screen.getByText("nginx:alpine")).toBeInTheDocument();
    });
  });

  it("renders back link to pods list", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: mockPod,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePod>);

    const { wrapper } = createWrapper();
    render(
      <MemoryRouter initialEntries={["/pods/pod-1"]}>
        <Routes>
          <Route path="/pods/:id" element={<PodDetailPage />} />
        </Routes>
      </MemoryRouter>,
      { wrapper }
    );

    await waitFor(() => {
      expect(screen.getByText(/Back to Pods/i)).toBeInTheDocument();
    });
  });

  it("renders cluster information", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: mockPod,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePod>);

    const { wrapper } = createWrapper();
    render(
      <MemoryRouter initialEntries={["/pods/pod-1"]}>
        <Routes>
          <Route path="/pods/:id" element={<PodDetailPage />} />
        </Routes>
      </MemoryRouter>,
      { wrapper }
    );

    await waitFor(() => {
      expect(screen.getByText("Local Cluster")).toBeInTheDocument();
    });
  });

  it("renders environment variables", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: mockPod,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePod>);

    const { wrapper } = createWrapper();
    render(
      <MemoryRouter initialEntries={["/pods/pod-1"]}>
        <Routes>
          <Route path="/pods/:id" element={<PodDetailPage />} />
        </Routes>
      </MemoryRouter>,
      { wrapper }
    );

    await waitFor(() => {
      expect(screen.getByText("Environment Variables")).toBeInTheDocument();
    });
  });

  it("renders resource information", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: mockPod,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePod>);

    const { wrapper } = createWrapper();
    render(
      <MemoryRouter initialEntries={["/pods/pod-1"]}>
        <Routes>
          <Route path="/pods/:id" element={<PodDetailPage />} />
        </Routes>
      </MemoryRouter>,
      { wrapper }
    );

    await waitFor(() => {
      expect(screen.getByText("Resources")).toBeInTheDocument();
    });
  });
});
