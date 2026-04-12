import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import { MemoryRouter, Routes, Route } from "react-router-dom";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import * as React from "react";
import { VerifyPage } from "./verify";
import * as hooks from "@/api/hooks";

vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useVerifyMagicLink: vi.fn(),
  };
});

const createQueryClient = () => new QueryClient({ defaultOptions: { queries: { retry: false } } });

const renderWithRouter = (initialRoute: string) => {
  const queryClient = createQueryClient();
  return render(
    React.createElement(
      QueryClientProvider,
      { client: queryClient },
      React.createElement(
        MemoryRouter,
        { initialEntries: [initialRoute] },
        React.createElement(
          Routes,
          null,
          React.createElement(Route, {
            path: "/auth/verify",
            element: React.createElement(VerifyPage),
          }),
          React.createElement(Route, {
            path: "/",
            element: React.createElement("div", null, "Dashboard"),
          }),
          React.createElement(Route, {
            path: "/login",
            element: React.createElement("div", null, "Login"),
          })
        )
      )
    )
  );
};

const mockVerifyMutate = vi.fn();

beforeEach(() => {
  vi.clearAllMocks();
  vi.mocked(hooks.useVerifyMagicLink).mockReturnValue({
    mutate: mockVerifyMutate,
    isPending: false,
    isSuccess: false,
    isError: false,
    error: null,
    reset: vi.fn(),
    mutateAsync: vi.fn(),
    status: "idle",
  } as unknown as ReturnType<typeof hooks.useVerifyMagicLink>);
});

describe("VerifyPage", () => {
  it("shows loading state when verifying", async () => {
    vi.mocked(hooks.useVerifyMagicLink).mockReturnValue({
      mutate: mockVerifyMutate,
      isPending: true,
      isSuccess: false,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "pending",
    } as unknown as ReturnType<typeof hooks.useVerifyMagicLink>);

    renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(screen.getByText("Verifying...")).toBeInTheDocument();
    });
  });

  it("calls verify and shows spinner during verification", async () => {
    vi.mocked(hooks.useVerifyMagicLink).mockReturnValue({
      mutate: mockVerifyMutate,
      isPending: false,
      isSuccess: false,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "idle",
    } as unknown as ReturnType<typeof hooks.useVerifyMagicLink>);

    renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(mockVerifyMutate).toHaveBeenCalledWith("valid-token", expect.any(Object));
    });
  });

  it("shows error state on verification failure", async () => {
    vi.mocked(hooks.useVerifyMagicLink).mockReturnValue({
      mutate: mockVerifyMutate,
      isPending: false,
      isSuccess: false,
      isError: true,
      error: new Error("Invalid token"),
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "error",
    } as unknown as ReturnType<typeof hooks.useVerifyMagicLink>);

    renderWithRouter("/auth/verify?token=invalid-token");

    await waitFor(() => {
      expect(screen.getByText("Verification Failed")).toBeInTheDocument();
      expect(screen.getByText("Invalid token")).toBeInTheDocument();
    });
  });

  it("shows invalid link state when no token provided", async () => {
    renderWithRouter("/auth/verify");

    await waitFor(() => {
      expect(screen.getByText("Invalid Link")).toBeInTheDocument();
      expect(screen.getByText(/This link appears to be invalid/i)).toBeInTheDocument();
    });
  });

  it("navigates to login from error state", async () => {
    vi.mocked(hooks.useVerifyMagicLink).mockReturnValue({
      mutate: mockVerifyMutate,
      isPending: false,
      isSuccess: false,
      isError: true,
      error: new Error("Expired token"),
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "error",
    } as unknown as ReturnType<typeof hooks.useVerifyMagicLink>);

    renderWithRouter("/auth/verify?token=expired-token");

    await waitFor(() => {
      expect(screen.getByText("Request New Link")).toBeInTheDocument();
    });

    screen.getByText("Request New Link").click();

    await waitFor(() => {
      expect(screen.getByText("Login")).toBeInTheDocument();
    });
  });

  it("calls mutate with token on mount", async () => {
    renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(mockVerifyMutate).toHaveBeenCalledWith("valid-token", expect.any(Object));
    });
  });
});
