import { describe, it, expect, vi } from "vitest";
import { renderHook } from "@testing-library/react";
import { usePodActionsContext, PodActionsProvider } from "./PodActionsContext";
import * as hooks from "@/api/hooks";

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

describe("PodActionsContext", () => {
  beforeEach(() => {
    vi.clearAllMocks();

    // Default mock implementations
    vi.mocked(hooks.useDeployPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDeployPod>);

    vi.mocked(hooks.useStopPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useStopPod>);

    vi.mocked(hooks.useStartPod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useStartPod>);

    vi.mocked(hooks.useDeletePod).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDeletePod>);

    vi.mocked(hooks.useDestroyK8s).mockReturnValue({
      mutateAsync: vi.fn(),
      isPending: false,
      error: null,
    } as unknown as ReturnType<typeof hooks.useDestroyK8s>);
  });

  it("throws error when used outside PodActionsProvider", () => {
    // Suppress console.error for this test (React will log the error)
    const consoleSpy = vi.spyOn(console, "error").mockImplementation(() => {});

    expect(() => {
      renderHook(() => usePodActionsContext());
    }).toThrow("usePodActionsContext must be used within PodActionsProvider");

    consoleSpy.mockRestore();
  });

  it("returns context value when used inside PodActionsProvider", () => {
    const wrapper = ({ children }: { children: React.ReactNode }) => (
      <PodActionsProvider>{children}</PodActionsProvider>
    );

    const { result } = renderHook(() => usePodActionsContext(), { wrapper });

    // Should return the mutations object
    expect(result.current.mutations).toBeDefined();
    expect(result.current.mutations.deploy).toBeDefined();
    expect(result.current.mutations.stop).toBeDefined();
    expect(result.current.mutations.start).toBeDefined();
    expect(result.current.mutations.destroyK8s).toBeDefined();
    expect(result.current.mutations.delete).toBeDefined();
  });

  it("maintains stable mutation references across renders", () => {
    const wrapper = ({ children }: { children: React.ReactNode }) => (
      <PodActionsProvider>{children}</PodActionsProvider>
    );

    const { result, rerender } = renderHook(() => usePodActionsContext(), { wrapper });

    const firstRenderMutations = result.current.mutations;

    // Force re-render
    rerender();

    const secondRenderMutations = result.current.mutations;

    // Mutations object should be the same reference (stable)
    // This is critical to prevent cascading re-renders
    expect(secondRenderMutations).toBe(firstRenderMutations);
  });
});
