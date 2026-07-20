import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor, fireEvent } from "@testing-library/react";
import { PodListPage } from "./index";
import * as hooks from "@/api/hooks";
import * as auth from "@/features/auth";
import { createWrapper } from "@/test/utils";

// Mock the hooks
vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    usePods: vi.fn(),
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

const mockPods = [
  {
    id: "pod-1",
    name: "Test Pod 1",
    slug: "test-pod-1",
    image: "nginx:alpine",
    port: 80,
    subdomain: "test-1",
    status: "running" as const,
    status_message: null,
    deployed_at: null,
    cpu_cores: "0.5",
    memory_mb: 256,
    storage_gb: 0,
    env_vars: {},
    namespace: "app-pod-1",
    inserted_at: "2026-05-04T12:00:00Z",
    updated_at: "2026-05-04T12:00:00Z",
    clusterId: "cluster-1",
    userId: "user-1",
  },
  {
    id: "pod-2",
    name: "Test Pod 2",
    slug: "test-pod-2",
    image: "redis:alpine",
    port: 6379,
    subdomain: "test-2",
    status: "stopped" as const,
    status_message: null,
    deployed_at: null,
    cpu_cores: "0.25",
    memory_mb: 128,
    storage_gb: 0,
    env_vars: {},
    namespace: null,
    inserted_at: "2026-05-04T12:00:00Z",
    updated_at: "2026-05-04T12:00:00Z",
    clusterId: "cluster-1",
    userId: "user-1",
  },
];

const mockUser = {
  id: "user-1",
  email: "test@example.com",
  confirmed_at: "2026-05-04T12:00:00Z",
  last_sign_in_at: "2026-05-04T12:00:00Z",
};

describe("PodListPage", () => {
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
  });

  it("renders loading state", () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: undefined,
      isLoading: true,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    expect(document.querySelector(".animate-spin")).toBeInTheDocument();
  });

  it("renders list of pods", async () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: mockPods,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Test Pod 1")).toBeInTheDocument();
      expect(screen.getByText("Test Pod 2")).toBeInTheDocument();
    });
  });

  it("renders empty state when no pods", async () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: [],
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("No pods yet")).toBeInTheDocument();
      expect(screen.getByText("Deploy Your First App")).toBeInTheDocument();
    });
  });

  it("renders error state with retry button", async () => {
    const mockRefetch = vi.fn();
    vi.mocked(hooks.usePods).mockReturnValue({
      data: undefined,
      isLoading: false,
      isError: true,
      error: new Error("Failed to load pods"),
      refetch: mockRefetch,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Failed to load pods")).toBeInTheDocument();
    });

    const retryButton = screen.getByText("Retry");
    expect(retryButton).toBeInTheDocument();

    fireEvent.click(retryButton);
    expect(mockRefetch).toHaveBeenCalled();
  });

  it("has Create Pod button", async () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: mockPods,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Create Pod")).toBeInTheDocument();
    });
  });

  it("displays page title and description", async () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: mockPods,
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Your Pods")).toBeInTheDocument();
      expect(screen.getByText("Manage your containerized applications")).toBeInTheDocument();
    });
  });

  it("shows polling indicator when pods are in transitional states", async () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: [{ ...mockPods[0], status: "deploying" as const }],
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Polling for status updates...")).toBeInTheDocument();
    });
  });

  it("shows polling indicator when pods are in the starting state", async () => {
    vi.mocked(hooks.usePods).mockReturnValue({
      data: [{ ...mockPods[0], status: "starting" as const }],
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<PodListPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Polling for status updates...")).toBeInTheDocument();
    });
  });

  // Note: Auth error handling is now in AuthenticatedLayout component
  // Those tests should be in AuthenticatedLayout.test.tsx
});
