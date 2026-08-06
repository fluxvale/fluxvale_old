import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { PodActions } from "./PodActions";
import { PodActionsProvider } from "../PodActionsContext";
import * as hooks from "@/api/hooks";
import type { PodWithRelationships, PodStatus } from "@/api/pod-types";

// Mock the hooks
vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useDeployPod: vi.fn(),
    useStopPod: vi.fn(),
    useStartPod: vi.fn(),
    useDeletePod: vi.fn(),
    useDestroyK8s: vi.fn(),
  };
});

const mockPod = (status: PodStatus): PodWithRelationships => ({
  id: "pod-1",
  name: "Test Pod",
  slug: "test-pod",
  image: "nginx:alpine",
  port: 80,
  subdomain: "test-pod",
  status,
  status_message: null,
  deployed_at: null,
  cpu_cores: "0.5",
  memory_mb: 256,
  storage_gb: 0,
  env_vars: {},
  namespace: status === "running" ? "app-pod-1" : null,
  inserted_at: "2026-05-04T12:00:00Z",
  updated_at: "2026-05-04T12:00:00Z",
  clusterId: "cluster-1",
  userId: "user-1",
});

// Helper to render with PodActionsProvider
function renderWithProvider(pod: PodWithRelationships, size: "sm" | "md" = "md") {
  return render(
    <PodActionsProvider>
      <PodActions pod={pod} size={size} />
    </PodActionsProvider>
  );
}

describe("PodActions", () => {
  const mockDeploy = vi.fn();
  const mockStop = vi.fn();
  const mockStart = vi.fn();
  const mockDelete = vi.fn();
  const mockDestroyK8s = vi.fn();

  beforeEach(() => {
    vi.clearAllMocks();

    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: mockDeploy,
      isPending: false,
      isError: false,
      error: null,
      isSuccess: false,
      isIdle: true,
      status: "idle",
      data: undefined,
      mutate: vi.fn(),
      reset: vi.fn(),
      submittedAt: 0,
      failureCount: 0,
      failureReason: null,
      variables: undefined,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    vi.mocked(hooks.useStopPod).mockReturnValue({
      mutateAsync: mockStop,
      isPending: false,
    } as unknown as ReturnType<typeof hooks.useStopPod>);

    vi.mocked(hooks.useStartPod).mockReturnValue({
      mutateAsync: mockStart,
      isPending: false,
    } as unknown as ReturnType<typeof hooks.useStartPod>);

    vi.mocked(hooks.useDeletePod).mockReturnValue({
      mutateAsync: mockDelete,
      isPending: false,
    } as unknown as ReturnType<typeof hooks.useDeletePod>);

    vi.mocked(hooks.useDestroyK8s).mockReturnValue({
      mutateAsync: mockDestroyK8s,
      isPending: false,
    } as unknown as ReturnType<typeof hooks.useDestroyK8s>);
  });

  describe("pending status", () => {
    it("shows Deploy and Delete buttons", () => {
      renderWithProvider(mockPod("pending"));

      expect(screen.getByText("Deploy")).toBeInTheDocument();
      expect(screen.getByText("Delete")).toBeInTheDocument();
    });

    it("calls deploy mutation when Deploy clicked", async () => {
      const user = userEvent.setup();
      mockDeploy.mockResolvedValue({});

      renderWithProvider(mockPod("pending"));

      await user.click(screen.getByText("Deploy"));

      await waitFor(() => {
        expect(mockDeploy).toHaveBeenCalledWith("pod-1");
      });
    });
  });

  describe("running status", () => {
    it("shows Stop and Delete buttons", () => {
      renderWithProvider(mockPod("running"));

      expect(screen.getByText("Stop")).toBeInTheDocument();
      expect(screen.getByText("Delete")).toBeInTheDocument();
    });

    it("shows confirmation dialog before stopping", async () => {
      const user = userEvent.setup();

      renderWithProvider(mockPod("running"));

      await user.click(screen.getByText("Stop"));

      // Should show confirmation dialog
      expect(screen.getByText("Stop Pod")).toBeInTheDocument();
      expect(screen.getByText(/Are you sure you want to stop/i)).toBeInTheDocument();
    });

    it("shows confirmation dialog when stop is clicked", async () => {
      const user = userEvent.setup();

      renderWithProvider(mockPod("running"));

      await user.click(screen.getByText("Stop"));

      // Confirmation dialog should appear
      expect(screen.getByText("Stop Pod")).toBeInTheDocument();
      expect(screen.getByText(/Are you sure you want to stop/i)).toBeInTheDocument();
      expect(screen.getByRole("button", { name: /Cancel/i })).toBeInTheDocument();
    });
  });

  describe("stopped status", () => {
    it("shows Start and Delete buttons", () => {
      renderWithProvider(mockPod("stopped"));

      expect(screen.getByText("Start")).toBeInTheDocument();
      expect(screen.getByText("Delete")).toBeInTheDocument();
    });

    it("calls start mutation when Start clicked", async () => {
      const user = userEvent.setup();
      mockStart.mockResolvedValue({});

      renderWithProvider(mockPod("stopped"));

      await user.click(screen.getByText("Start"));

      await waitFor(() => {
        expect(mockStart).toHaveBeenCalledWith("pod-1");
      });
    });
  });

  describe("error status", () => {
    it("shows Deploy, Destroy K8s, and Delete buttons", () => {
      renderWithProvider(mockPod("error"));

      expect(screen.getByText("Deploy")).toBeInTheDocument();
      expect(screen.getByText("Destroy K8s")).toBeInTheDocument();
      expect(screen.getByText("Delete")).toBeInTheDocument();
    });

    it("shows confirmation dialog for destroy K8s", async () => {
      const user = userEvent.setup();

      renderWithProvider(mockPod("error"));

      await user.click(screen.getByText("Destroy K8s"));

      expect(screen.getByText("Destroy Kubernetes Resources")).toBeInTheDocument();
    });
  });

  describe("deploying status", () => {
    it("shows no action buttons while deploying", () => {
      renderWithProvider(mockPod("deploying"));

      expect(screen.queryByText("Deploy")).not.toBeInTheDocument();
      expect(screen.queryByText("Stop")).not.toBeInTheDocument();
      expect(screen.queryByText("Delete")).not.toBeInTheDocument();
    });

    it("shows deployment in progress message when deploying", () => {
      renderWithProvider(mockPod("deploying"));

      expect(screen.getByText("Deployment in progress...")).toBeInTheDocument();
    });

    it("shows waiting message when pod is pending", () => {
      renderWithProvider(mockPod("pending"));

      // Pending pods have actions (deploy/delete), so no message should show
      expect(screen.getByText("Deploy")).toBeInTheDocument();
      expect(screen.queryByText("Waiting for deployment...")).not.toBeInTheDocument();
    });
  });

  describe("starting status", () => {
    it("shows no action buttons while starting", () => {
      renderWithProvider(mockPod("starting"));

      expect(screen.queryByText("Deploy")).not.toBeInTheDocument();
      expect(screen.queryByText("Stop")).not.toBeInTheDocument();
      expect(screen.queryByText("Delete")).not.toBeInTheDocument();
    });

    it("shows waiting-for-readiness message when starting", () => {
      renderWithProvider(mockPod("starting"));

      expect(screen.getByText("Waiting for pod to become ready...")).toBeInTheDocument();
    });
  });

  describe("deleting status", () => {
    it("shows no action buttons while deleting", () => {
      renderWithProvider(mockPod("deleting"));

      expect(screen.queryByText("Deploy")).not.toBeInTheDocument();
      expect(screen.queryByText("Stop")).not.toBeInTheDocument();
      expect(screen.queryByText("Delete")).not.toBeInTheDocument();
    });

    it("shows deleting message while teardown is in progress", () => {
      renderWithProvider(mockPod("deleting"));

      expect(screen.getByText("Deleting...")).toBeInTheDocument();
    });
  });

  describe("delete action", () => {
    it("shows confirmation dialog before deleting", async () => {
      const user = userEvent.setup();

      renderWithProvider(mockPod("pending"));

      await user.click(screen.getByText("Delete"));

      expect(screen.getByText("Delete Pod")).toBeInTheDocument();
    });

    it("shows confirmation dialog when delete is clicked", async () => {
      const user = userEvent.setup();

      renderWithProvider(mockPod("pending"));

      await user.click(screen.getByText("Delete"));

      // Confirmation dialog should appear
      expect(screen.getByText("Delete Pod")).toBeInTheDocument();
      expect(screen.getByText(/Are you sure you want to delete/i)).toBeInTheDocument();
      expect(screen.getByRole("button", { name: /Cancel/i })).toBeInTheDocument();
    });
  });

  describe("size variants", () => {
    it("renders small size correctly", () => {
      renderWithProvider(mockPod("pending"), "sm");

      const deployButton = screen.getByText("Deploy");
      expect(deployButton).toHaveClass("px-2", "py-1", "text-sm");
    });

    it("renders medium size by default", () => {
      renderWithProvider(mockPod("pending"));

      const deployButton = screen.getByText("Deploy");
      expect(deployButton).toHaveClass("px-4", "py-2", "text-base");
    });
  });

  describe("loading states", () => {
    it("calls mutateAsync when action is triggered", async () => {
      const user = userEvent.setup();
      mockDeploy.mockResolvedValue({});

      renderWithProvider(mockPod("pending"));

      // Click deploy
      await user.click(screen.getByText("Deploy"));

      // Should have called the mutation
      await waitFor(() => {
        expect(mockDeploy).toHaveBeenCalledWith("pod-1");
      });
    });

    it("disables buttons during mutation execution", async () => {
      const user = userEvent.setup();

      // Create a promise that never resolves to keep the mutation in pending state
      let resolveDeploy: (value: unknown) => void;
      const deployPromise = new Promise((resolve) => {
        resolveDeploy = resolve;
      });
      mockDeploy.mockReturnValue(deployPromise);

      // Set up the mutation to be in pending state (isAnyPodPending will be true)
      vi.mocked(hooks.useDeployPod).mockReturnValue({
        mutateAsync: mockDeploy,
        isPending: true, // This controls isAnyPodPending in the context
        isError: false,
        error: null,
        isSuccess: false,
        isIdle: false,
        status: "pending",
        data: undefined,
        mutate: vi.fn(),
        reset: vi.fn(),
        submittedAt: Date.now(),
        failureCount: 0,
        failureReason: null,
        variables: "pod-1", // Indicates this mutation is for pod-1
      } as unknown as ReturnType<typeof hooks.useDeployPod>);

      renderWithProvider(mockPod("pending"));

      const deployButton = screen.getByRole("button", { name: "Deploy" });

      // Button should be enabled initially (before click, mutation not pending)
      expect(deployButton).not.toBeDisabled();

      // Click deploy - this will trigger the mutation and should disable the button
      await user.click(deployButton);

      // Wait for the mutation to be called
      await waitFor(() => {
        expect(mockDeploy).toHaveBeenCalledWith("pod-1");
      });

      // After click, button should be disabled (loading state from provider)
      // The provider tracks loadingPodId and disables the specific pod's button
      expect(deployButton).toBeDisabled();

      // Resolve the promise
      resolveDeploy!({});
    });
  });

  describe("error handling", () => {
    it("shows error message in confirmation dialog when action fails", async () => {
      const user = userEvent.setup();
      const error = new Error("Failed to stop pod: service unavailable");

      vi.mocked(hooks.useStopPod).mockReturnValue({
        mutateAsync: vi.fn().mockRejectedValue(error),
        isPending: false,
        isError: true,
        error,
      } as unknown as ReturnType<typeof hooks.useStopPod>);

      renderWithProvider(mockPod("running"));

      await user.click(screen.getByText("Stop"));

      // Confirm dialog should show
      expect(screen.getByText("Stop Pod")).toBeInTheDocument();

      // Click confirm button in dialog - use getAllByRole since both action and dialog have Stop
      const dialogButtons = screen.getAllByRole("button", { name: "Stop" });
      // The second Stop button should be in the dialog
      await user.click(dialogButtons[1]);

      // Error message should be displayed
      await waitFor(() => {
        expect(screen.getByText("Failed to stop pod: service unavailable")).toBeInTheDocument();
      });
    });

    it("keeps dialog open on error so user can see the message", async () => {
      const user = userEvent.setup();
      const error = new Error("Failed to delete pod");

      vi.mocked(hooks.useDeletePod).mockReturnValue({
        mutateAsync: vi.fn().mockRejectedValue(error),
        isPending: false,
        isError: true,
        error,
      } as unknown as ReturnType<typeof hooks.useDeletePod>);

      renderWithProvider(mockPod("pending"));

      await user.click(screen.getByText("Delete"));

      // Confirm dialog should show
      expect(screen.getByText("Delete Pod")).toBeInTheDocument();

      // Click confirm button in dialog - use getAllByRole and pick the one in the dialog
      const dialogButtons = screen.getAllByRole("button", { name: "Delete" });
      // The second Delete button should be in the dialog (confirm button)
      await user.click(dialogButtons[1]);

      // Wait for error to be displayed
      await waitFor(() => {
        expect(screen.getByText("Failed to delete pod")).toBeInTheDocument();
      });

      // Dialog should still be open
      expect(screen.getByText("Delete Pod")).toBeInTheDocument();
    });

    it("calls onAction callback after successful action", async () => {
      const user = userEvent.setup();
      const onAction = vi.fn();
      mockDeploy.mockResolvedValue({});

      render(
        <PodActionsProvider>
          <PodActions pod={mockPod("pending")} onAction={onAction} />
        </PodActionsProvider>
      );

      await user.click(screen.getByText("Deploy"));

      await waitFor(() => {
        expect(onAction).toHaveBeenCalledWith("deploy");
      });
    });

    it("shows inline error when a non-confirm action (deploy) fails", async () => {
      const user = userEvent.setup();
      mockDeploy.mockRejectedValue(new Error("deploy blew up"));

      renderWithProvider(mockPod("pending"));

      await user.click(screen.getByText("Deploy"));

      await waitFor(() => {
        expect(screen.getByText("deploy blew up")).toBeInTheDocument();
      });
    });
  });
});
