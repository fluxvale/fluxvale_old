import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen } from "@testing-library/react";
import { NewPodPage } from "./new";
import * as hooks from "@/api/hooks";
import * as auth from "@/features/auth";
import { createWrapper } from "@/test/utils";

// Mock the hooks
vi.mock("@/api/hooks", async () => {
  const actual = await vi.importActual<typeof import("@/api/hooks")>("@/api/hooks");
  return {
    ...actual,
    useLogout: vi.fn(),
    useClusters: vi.fn(),
  };
});

vi.mock("@/features/auth", async () => {
  const actual = await vi.importActual<typeof import("@/features/auth")>("@/features/auth");
  return {
    ...actual,
    useRequireAuth: vi.fn(),
  };
});

const mockUser = {
  id: "user-1",
  email: "test@example.com",
  confirmed_at: "2026-05-04T12:00:00Z",
  last_sign_in_at: "2026-05-04T12:00:00Z",
};

describe("NewPodPage", () => {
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
      data: [],
      isLoading: false,
    } as unknown as ReturnType<typeof hooks.useClusters>);
  });

  it("renders page title", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<NewPodPage />, { wrapper });

    expect(screen.getByText("Create New Pod")).toBeInTheDocument();
    expect(
      screen.getByText("Deploy a containerized application to the cluster")
    ).toBeInTheDocument();
  });

  it("renders CreatePodForm", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<NewPodPage />, { wrapper });

    // Form should be present with all fields
    expect(screen.getByLabelText(/Pod Name/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Slug/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/Docker Image/i)).toBeInTheDocument();
  });

  it("renders Cancel button", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    render(<NewPodPage />, { wrapper });

    expect(screen.getByRole("button", { name: /Cancel/i })).toBeInTheDocument();
  });

  it("has correct page layout", () => {
    const { wrapper } = createWrapper({ withRouter: true });
    const { container } = render(<NewPodPage />, { wrapper });

    // Should have the form container
    expect(container.querySelector("form")).toBeInTheDocument();
  });

  it("renders auth error state with refresh button", () => {
    vi.mocked(auth.useRequireAuth).mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: true,
      error: new Error("Network connection failed"),
    });

    const { wrapper } = createWrapper({ withRouter: true });
    render(<NewPodPage />, { wrapper });

    expect(screen.getByText("Failed to load your session")).toBeInTheDocument();
    expect(screen.getByText("Network connection failed")).toBeInTheDocument();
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

    const { wrapper } = createWrapper({ withRouter: true });
    render(<NewPodPage />, { wrapper });

    expect(screen.getByText("Failed to load your session")).toBeInTheDocument();
    expect(screen.getByText("Refresh Page")).toBeInTheDocument();
  });
});
