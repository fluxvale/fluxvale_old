import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { PodCard } from "./PodCard";
import { PodActionsProvider } from "../PodActionsContext";
import type { PodWithRelationships } from "@/api/pod-types";

// Mock the hooks used by PodActionsProvider
vi.mock("@/api/hooks", () => ({
  useDeployPod: () => ({
    mutateAsync: vi.fn(),
    isPending: false,
    error: null,
    variables: undefined,
  }),
  useStopPod: () => ({ mutateAsync: vi.fn(), isPending: false, error: null, variables: undefined }),
  useStartPod: () => ({
    mutateAsync: vi.fn(),
    isPending: false,
    error: null,
    variables: undefined,
  }),
  useDeletePod: () => ({
    mutateAsync: vi.fn(),
    isPending: false,
    error: null,
    variables: undefined,
  }),
  useDestroyK8s: () => ({
    mutateAsync: vi.fn(),
    isPending: false,
    error: null,
    variables: undefined,
  }),
}));

// Helper to render with PodActionsProvider and Router
function renderWithProviders(pod: PodWithRelationships) {
  return render(
    <MemoryRouter>
      <PodActionsProvider>
        <PodCard pod={pod} />
      </PodActionsProvider>
    </MemoryRouter>
  );
}

const mockPod: PodWithRelationships = {
  id: "pod-1",
  name: "Test Application",
  slug: "test-app",
  image: "nginx:alpine",
  port: 80,
  subdomain: "test-app",
  status: "running",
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
};

describe("PodCard", () => {
  it("renders pod name and image", () => {
    renderWithProviders(mockPod);

    expect(screen.getByText("Test Application")).toBeInTheDocument();
    expect(screen.getByText(/nginx:alpine · Port 80/)).toBeInTheDocument();
  });

  it("renders status badge", () => {
    renderWithProviders(mockPod);

    expect(screen.getByText("Running")).toBeInTheDocument();
  });

  it("renders resource information", () => {
    renderWithProviders(mockPod);

    expect(screen.getByText(/0.5 CPU · 256 MB RAM/)).toBeInTheDocument();
  });

  it("renders subdomain as a clickable link when running", () => {
    renderWithProviders(mockPod);

    const link = screen.getByRole("link", { name: /test-app\.fluxvale\.dev/ });
    expect(link).toHaveAttribute("href", "https://test-app.fluxvale.dev");
    expect(link).toHaveAttribute("target", "_blank");
    expect(link).toHaveAttribute("rel", "noopener noreferrer");
  });

  it("renders Not ready placeholder when subdomain exists but pod is not running", () => {
    const notRunningPod = { ...mockPod, status: "starting" as const };
    renderWithProviders(notRunningPod);

    expect(screen.getByText("Not ready")).toBeInTheDocument();
    expect(screen.queryByText(/test-app\.fluxvale\.dev/)).not.toBeInTheDocument();
  });

  it("does not render the subdomain line when subdomain is absent", () => {
    const noSubdomainPod = { ...mockPod, subdomain: "" };
    renderWithProviders(noSubdomainPod);

    expect(screen.queryByText(/fluxvale\.dev/)).not.toBeInTheDocument();
    expect(screen.queryByText("Not ready")).not.toBeInTheDocument();
  });

  it("links to pod detail page", () => {
    renderWithProviders(mockPod);

    const link = screen.getByText("Test Application");
    expect(link.tagName).toBe("A");
    expect(link).toHaveAttribute("href", "/pods/pod-1");
  });

  it("does not show storage when storage_gb is 0", () => {
    renderWithProviders(mockPod);

    // Resource info should not contain storage
    const resourceText = screen.getByText(/0.5 CPU/);
    expect(resourceText.textContent).not.toContain("GB storage");
  });

  it("shows storage when storage_gb is greater than 0", () => {
    const podWithStorage = { ...mockPod, storage_gb: 5 };
    renderWithProviders(podWithStorage);

    expect(screen.getByText(/· 5 GB storage/)).toBeInTheDocument();
  });
});
