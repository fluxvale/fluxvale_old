import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, fireEvent, waitFor } from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { MemoryRouter } from "react-router-dom";
import type { ReactNode } from "react";
import * as React from "react";
import { DashboardPage } from "./dashboard";
import * as hooks from "@/api/hooks";
import * as useRequireAuth from "@/features/auth";

// Mock the hooks
vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useLogout: vi.fn(),
  };
});

vi.mock("@/features/auth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/features/auth")>();
  return {
    ...actual,
    useRequireAuth: vi.fn(),
  };
});

const createWrapper = () => {
  const queryClient = new QueryClient({
    defaultOptions: {
      queries: {
        retry: false,
      },
    },
  });

  return function Wrapper({ children }: { children: ReactNode }) {
    return React.createElement(
      MemoryRouter,
      null,
      React.createElement(QueryClientProvider, { client: queryClient }, children)
    );
  };
};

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
    vi.mocked(hooks.useLogout).mockReturnValue({
      mutate: mockLogoutMutate,
      isPending: false,
      isSuccess: false,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "idle",
    } as unknown as ReturnType<typeof hooks.useLogout>);
  });

  it("shows loading state", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: undefined,
      isLoading: true,
      isAuthenticated: false,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    expect(document.querySelector(".animate-spin")).toBeInTheDocument();
  });

  it("renders dashboard with user info", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isLoading: false,
      isAuthenticated: true,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("FluxVale")).toBeInTheDocument();
    expect(screen.getAllByText("test@example.com").length).toBeGreaterThan(0);
    expect(screen.getByText("Welcome back!")).toBeInTheDocument();
  });

  it("shows user avatar with initial", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isLoading: false,
      isAuthenticated: true,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("T")).toBeInTheDocument();
  });

  it("calls logout with correct arguments when clicking sign out button", async () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isLoading: false,
      isAuthenticated: true,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    const logoutButton = screen.getByTitle("Sign out");
    fireEvent.click(logoutButton);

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
      isLoading: false,
      isAuthenticated: true,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    expect(screen.getAllByText("0").length).toBeGreaterThan(0);
    expect(screen.getByText("Active Apps")).toBeInTheDocument();
    expect(screen.getByText("Running Pods")).toBeInTheDocument();
    expect(screen.getByText("Uptime (24h)")).toBeInTheDocument();
  });

  it("shows get started section for new users", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isLoading: false,
      isAuthenticated: true,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("Get Started with FluxVale")).toBeInTheDocument();
    expect(screen.getByText(/You're now signed in as/i)).toBeInTheDocument();
    expect(screen.getByText("Deploy Your First App")).toBeInTheDocument();
  });

  it("shows free plan label", () => {
    vi.mocked(useRequireAuth.useRequireAuth).mockReturnValue({
      user: mockUser,
      isLoading: false,
      isAuthenticated: true,
      isRedirecting: false,
    });

    const wrapper = createWrapper();
    render(<DashboardPage />, { wrapper });

    expect(screen.getByText("Free Plan")).toBeInTheDocument();
  });
});
