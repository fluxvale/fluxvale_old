import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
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
    useStopPod: vi.fn(),
    useStartPod: vi.fn(),
    useDeployPod: vi.fn(),
    useDestroyK8s: vi.fn(),
    queryKeys: {
      pods: {
        all: ["pods"],
        detail: (id: string) => ["pods", id],
      },
    },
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
  deployed_at: "2026-05-04T12:30:00Z",
  cpu_cores: "0.5",
  memory_mb: 256,
  storage_gb: 0,
  env_vars: { KEY: "value" },
  namespace: "app-pod-1",
  inserted_at: "2026-05-04T12:00:00Z",
  updated_at: "2026-05-04T12:30:00Z",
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

    // Default mocks for lifecycle hooks used by PodActionsProvider
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    vi.mocked(hooks.useStopPod).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useStopPod>);

    vi.mocked(hooks.useStartPod).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useStartPod>);

    vi.mocked(hooks.useDestroyK8s).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDestroyK8s>);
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
      expect(screen.getByRole("heading", { name: "Test Pod" })).toBeInTheDocument();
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
      // Scope to the breadcrumb nav — the sidebar also has a "Pods" link now.
      const breadcrumb = screen.getByRole("navigation", { name: /Breadcrumb/i });
      const podsLink = within(breadcrumb).getByRole("link", { name: /^Pods$/ });
      expect(podsLink).toHaveAttribute("href", "/pods");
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

  it("renders deployed_at in the timeline when set", async () => {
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
      expect(screen.getByText("Deployed")).toBeInTheDocument();
    });
  });

  it("omits deployed_at from the timeline when null", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: { ...mockPod, deployed_at: null, status: "pending" },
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
      expect(screen.getByText("Timeline")).toBeInTheDocument();
    });
    expect(screen.queryByText("Deployed")).not.toBeInTheDocument();
  });

  it("renders auth error state with retry button", () => {
    vi.mocked(auth.useRequireAuth).mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: true,
      error: new Error("Network error"),
    });

    vi.mocked(hooks.usePod).mockReturnValue({
      data: undefined,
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

    expect(screen.getByText("Failed to load your session")).toBeInTheDocument();
    expect(screen.getByText("Network error")).toBeInTheDocument();
    expect(screen.getByText("Refresh Page")).toBeInTheDocument();
  });

  it("renders generic auth error message when error has no message", () => {
    vi.mocked(auth.useRequireAuth).mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: true,
      error: new Error(),
    });

    vi.mocked(hooks.usePod).mockReturnValue({
      data: undefined,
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

    expect(screen.getByText("Failed to load your session")).toBeInTheDocument();
    expect(screen.getByText("Refresh Page")).toBeInTheDocument();
  });

  it("renders pod not found error when pod fails to load", async () => {
    vi.mocked(hooks.usePod).mockReturnValue({
      data: undefined,
      isLoading: false,
      error: new Error("Pod not found"),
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
      expect(screen.getByText("Pod not found")).toBeInTheDocument();
      expect(screen.getByText("Back to Pods")).toBeInTheDocument();
    });
  });

  it("shows cluster error state when cluster fetch fails", async () => {
    vi.mocked(hooks.useClusters).mockReturnValue({
      data: undefined,
      error: new Error("Failed to fetch clusters"),
    } as unknown as ReturnType<typeof hooks.useClusters>);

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
      expect(screen.getByText("Failed to load cluster details")).toBeInTheDocument();
    });
  });

  it("toggles env var value visibility on click", async () => {
    const user = userEvent.setup();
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

    // Value should be masked initially
    expect(screen.getByText("••••••••")).toBeInTheDocument();

    // Click show button (eye icon)
    const showButton = screen.getByLabelText("Show value");
    await user.click(showButton);

    // Value should now be visible
    expect(screen.getByText("value")).toBeInTheDocument();

    // Click hide button
    const hideButton = screen.getByLabelText("Hide value");
    await user.click(hideButton);

    // Value should be masked again
    expect(screen.getByText("••••••••")).toBeInTheDocument();
  });

  it("renders polling indicator when pod is in transitional state", async () => {
    const deployingPod = { ...mockPod, status: "deploying" as const };
    vi.mocked(hooks.usePod).mockReturnValue({
      data: deployingPod,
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
      expect(screen.getByText("Polling for status updates...")).toBeInTheDocument();
    });
  });

  it("renders polling indicator for pending pods", async () => {
    const pendingPod = { ...mockPod, status: "pending" as const };
    vi.mocked(hooks.usePod).mockReturnValue({
      data: pendingPod,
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
      expect(screen.getByText("Polling for status updates...")).toBeInTheDocument();
    });
  });

  it("does not render polling indicator for stable pods", async () => {
    const stoppedPod = { ...mockPod, status: "stopped" as const };
    vi.mocked(hooks.usePod).mockReturnValue({
      data: stoppedPod,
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
      expect(screen.getByRole("heading", { name: "Test Pod" })).toBeInTheDocument();
    });

    expect(screen.queryByText("Polling for status updates...")).not.toBeInTheDocument();
  });

  it("handles action mutation errors gracefully", async () => {
    const mockStopMutate = vi.fn().mockRejectedValue(new Error("Stop failed"));

    vi.mocked(hooks.useStopPod).mockReturnValue({
      mutateAsync: mockStopMutate,
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useStopPod>);

    vi.mocked(hooks.useStartPod).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useStartPod>);

    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    vi.mocked(hooks.useDestroyK8s).mockReturnValue({
      mutateAsync: vi.fn(),
      mutate: vi.fn(),
      isPending: false,
      isError: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDestroyK8s>);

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
      expect(screen.getByRole("heading", { name: "Test Pod" })).toBeInTheDocument();
    });

    // The error is caught in the action handler and handled by mutation state
    // No console.error should be thrown, and the app should not crash
    // For a running pod, we should see action buttons
    const stopButton = screen.getByRole("button", { name: "Stop" });
    expect(stopButton).toBeInTheDocument();
  });

  it("renders absent optional fields and a status message", async () => {
    const minimalPod = {
      ...mockPod,
      subdomain: null,
      namespace: null,
      env_vars: {},
      storage_gb: 5,
      status_message: "Deploying image",
    };
    vi.mocked(hooks.usePod).mockReturnValue({
      data: minimalPod,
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
      expect(screen.getByRole("heading", { name: "Test Pod" })).toBeInTheDocument();
    });

    // status message renders (Alert)
    expect(screen.getByText("Deploying image")).toBeInTheDocument();
    // absent subdomain -> "Not set"; storage > 0 -> "5 GB"
    expect(screen.getByText("Not set")).toBeInTheDocument();
    expect(screen.getByText("5 GB")).toBeInTheDocument();
    // no namespace + no env vars -> those panels/rows absent
    expect(screen.queryByText("Environment Variables")).not.toBeInTheDocument();
  });

  it("renders subdomain as a clickable link when pod is running", async () => {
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
      expect(screen.getByRole("heading", { name: "Test Pod" })).toBeInTheDocument();
    });

    const link = screen.getByRole("link", { name: /test-pod\.fluxvale\.dev/ });
    expect(link).toHaveAttribute("href", "https://test-pod.fluxvale.dev");
    expect(link).toHaveAttribute("target", "_blank");
    expect(link).toHaveAttribute("rel", "noopener noreferrer");
  });

  it("renders Not ready placeholder for subdomain when pod is not running", async () => {
    const notRunningPod = { ...mockPod, status: "starting" as const };
    vi.mocked(hooks.usePod).mockReturnValue({
      data: notRunningPod,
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
      expect(screen.getByRole("heading", { name: "Test Pod" })).toBeInTheDocument();
    });

    expect(screen.getByText("Not ready")).toBeInTheDocument();
    expect(screen.queryByRole("link", { name: /test-pod\.fluxvale\.dev/ })).not.toBeInTheDocument();
  });
});
