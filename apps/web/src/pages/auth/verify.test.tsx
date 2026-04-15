import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import { VerifyPage } from "./verify";
import * as hooks from "@/api/hooks";
import { createWrapper } from "@/test/utils";

vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useVerifyMagicLink: vi.fn(),
  };
});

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

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify?token=valid-token"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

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

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify?token=valid-token"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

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

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify?token=invalid-token"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Verification Failed")).toBeInTheDocument();
      expect(screen.getByText("Invalid token")).toBeInTheDocument();
    });
  });

  it("shows invalid link state when no token provided", async () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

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

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify?token=expired-token"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

    await waitFor(() => {
      expect(screen.getByText("Request New Link")).toBeInTheDocument();
    });

    screen.getByText("Request New Link").click();

    await waitFor(() => {
      expect(screen.getByText("Login")).toBeInTheDocument();
    });
  });

  it("calls mutate with token on mount", async () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify?token=valid-token"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

    await waitFor(() => {
      expect(mockVerifyMutate).toHaveBeenCalledWith("valid-token", expect.any(Object));
    });
  });
});
