import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, fireEvent } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { AuthenticatedLayout } from "./AuthenticatedLayout";
import { createMockMutation } from "@/test/utils";

vi.mock("@/features/auth", () => ({
  useRequireAuth: vi.fn(),
}));

vi.mock("@/api/hooks", () => ({
  useLogout: vi.fn(),
}));

import { useRequireAuth } from "@/features/auth";
import { useLogout } from "@/api/hooks";

const mockedUseRequireAuth = vi.mocked(useRequireAuth);
const mockedUseLogout = vi.mocked(useLogout);

function renderLayout(props: React.ComponentProps<typeof AuthenticatedLayout>) {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter>
        <AuthenticatedLayout {...props} />
      </MemoryRouter>
    </QueryClientProvider>
  );
}

describe("AuthenticatedLayout", () => {
  beforeEach(() => {
    mockedUseRequireAuth.mockReset();
    mockedUseLogout.mockReset();
    mockedUseLogout.mockReturnValue(createMockMutation());
  });

  it("renders the auth-error fallback when isAuthError is true", () => {
    mockedUseRequireAuth.mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: true,
      error: new Error("session blew up"),
    });

    renderLayout({ children: <div>page</div> });

    expect(
      screen.getByRole("heading", { name: "Failed to load your session" })
    ).toBeInTheDocument();
    expect(screen.getByText("session blew up")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Refresh Page" })).toBeInTheDocument();
  });

  it("renders the 'Go Back' button when onAuthError is provided alongside an auth error", () => {
    const onAuthError = vi.fn();
    mockedUseRequireAuth.mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: true,
      error: null,
    });

    renderLayout({ children: <div>page</div>, onAuthError });

    expect(screen.getByRole("button", { name: "Go Back" })).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Go Back" }));
    expect(onAuthError).toHaveBeenCalledOnce();
  });

  it("renders the logout error banner when logout fails", async () => {
    mockedUseRequireAuth.mockReturnValue({
      user: {
        id: "u1",
        email: "user@example.com",
        confirmed_at: "2026-04-10T00:00:00Z",
        last_sign_in_at: "2026-04-10T10:00:00Z",
      },
      isBlocked: false,
      isAuthenticated: true,
      isError: false,
      error: null,
    });

    // Simulate a failed logout: capture the onError callback and invoke it.
    mockedUseLogout.mockReturnValue(
      createMockMutation({
        mutate: vi.fn((_vars, opts) => {
          opts?.onError?.(new Error("session conflict"));
        }),
      })
    );

    renderLayout({ children: <div>page</div> });

    // The logout error banner only appears after the logout mutation fails,
    // so trigger it by clicking the sign-out button in the sidebar footer.
    fireEvent.click(screen.getByRole("button", { name: "Sign out" }));

    expect(await screen.findByText("session conflict")).toBeInTheDocument();
  });

  it("shows a generic logout error when the error is not an Error instance", async () => {
    mockedUseRequireAuth.mockReturnValue({
      user: {
        id: "u1",
        email: "user@example.com",
        confirmed_at: "2026-04-10T00:00:00Z",
        last_sign_in_at: "2026-04-10T10:00:00Z",
      },
      isBlocked: false,
      isAuthenticated: true,
      isError: false,
      error: null,
    });
    mockedUseLogout.mockReturnValue(
      createMockMutation({
        mutate: vi.fn((_vars, opts) => {
          opts?.onError?.("a non-Error failure");
        }),
      })
    );

    renderLayout({ children: <div>page</div> });

    fireEvent.click(screen.getByRole("button", { name: "Sign out" }));

    expect(await screen.findByText("Logout failed. Please try again.")).toBeInTheDocument();
  });

  it("renders a centered spinner while the session is loading (no user yet)", () => {
    mockedUseRequireAuth.mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: false,
      error: null,
    });

    renderLayout({ children: <div>page</div> });

    expect(document.querySelector(".animate-spin")).toBeInTheDocument();
    expect(screen.queryByText("page")).not.toBeInTheDocument();
  });

  it("reloads the page when the auth-error Refresh button is clicked", () => {
    mockedUseRequireAuth.mockReturnValue({
      user: null,
      isBlocked: false,
      isAuthenticated: false,
      isError: true,
      error: new Error("session blew up"),
    });
    const reload = vi.fn();
    Object.defineProperty(window, "location", {
      value: { reload, href: "" },
      writable: true,
    });

    renderLayout({ children: <div>page</div> });

    fireEvent.click(screen.getByRole("button", { name: "Refresh Page" }));

    expect(reload).toHaveBeenCalledOnce();
  });
});
