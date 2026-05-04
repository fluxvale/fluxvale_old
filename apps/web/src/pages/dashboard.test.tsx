import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { DashboardPage } from "./dashboard";
import * as hooks from "@/api/hooks";
import * as useRequireAuth from "@/features/auth";
import { createWrapper, createMockLogout } from "@/test/utils";

// Mock the hooks
vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useLogout: vi.fn(),
    usePods: vi.fn(),
  };
});

vi.mock("@/features/auth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/features/auth")>();
  return {
    ...actual,
    useRequireAuth: vi.fn(),
  };
});

describe("DashboardPage", () => {
  const mockLogoutMutate = vi.fn();
  const mockUser = {
    id: "user-1",
    email: "test@example.com",
    confirmed_at: "2026-04-10T00:00:00Z",
    last_sign_in_at: "2026-04-10T10:00:00Z",
  };

  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(hooks.useLogout).mockReturnValue(createMockLogout({ mutate: mockLogoutMutate }));
    // Default to no pods for most tests
    vi.mocked(hooks.usePods).mockReturnValue({
      data: undefined,
      isLoading: false,
      error: null,
    } as ReturnType<typeof hooks.usePods>);
  });

  it("returns null when blocked", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: undefined,
      isBlocked: true,
      isAuthenticated: false,
    });

    const { wrapper } = createWrapper({ withRouter: true });
    const { container } = render(<DashboardPage />, { wrapper });

    // When blocked, page returns null (AuthenticatedLayout handles loading UI)
    expect(container.firstChild).toBeNull();
  });

  it("renders dashboard with user info", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
    });

    const { wrapper } = createWrapper({ withRouter: true });
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("FluxVale")).toBeInTheDocument();
    expect(screen.getAllByText("test@example.com")).toHaveLength(2);
    expect(screen.getByText("Welcome back!")).toBeInTheDocument();
  });

  it("shows user avatar with initial", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
    });

    const { wrapper } = createWrapper({ withRouter: true });
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("T")).toBeInTheDocument();
  });

  it("calls logout with correct arguments when clicking sign out button", async () => {
    const user = userEvent.setup();
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
    });

    const { wrapper } = createWrapper({ withRouter: true });
    render(<DashboardPage />, { wrapper });

    const logoutButton = screen.getByTitle("Sign out");
    await user.click(logoutButton);

    await waitFor(() => {
      expect(mockLogoutMutate).toHaveBeenCalledWith(
        undefined,
        expect.objectContaining({ onSuccess: expect.any(Function) })
      );
    });
  });

  it("shows stats cards with zero values", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
    });

    const { wrapper } = createWrapper({ withRouter: true });
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("Total Pods")).toBeInTheDocument();
    expect(screen.getByText("Running Pods")).toBeInTheDocument();
    expect(screen.getByText("Uptime (coming soon)")).toBeInTheDocument();
  });

  it("shows get started section for new users", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
    });
    // Mock empty pods array to show "Deploy Your First App" button
    vi.mocked(hooks.usePods).mockReturnValue({
      data: [],
      isLoading: false,
      error: null,
    } as ReturnType<typeof hooks.usePods>);

    const { wrapper } = createWrapper({ withRouter: true });
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("Get Started with FluxVale")).toBeInTheDocument();
    expect(screen.getByText(/You're now signed in as/i)).toBeInTheDocument();
    expect(screen.getByText("Deploy Your First App")).toBeInTheDocument();
  });

  it("shows free plan label", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isBlocked: false,
      isAuthenticated: true,
    });

    const { wrapper } = createWrapper({ withRouter: true });
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("Free Plan")).toBeInTheDocument();
  });
});
