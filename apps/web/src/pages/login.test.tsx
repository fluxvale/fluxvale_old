import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { LoginPage } from "./login";
import * as hooks from "@/api/hooks";
import { createWrapper } from "@/test/utils";

vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useRequestMagicLink: vi.fn(),
    useMe: vi.fn(),
  };
});

describe("LoginPage", () => {
  const mockMutate = vi.fn();

  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
      isError: false,
      error: null,
      isPending: false,
      isSuccess: false,
      status: "success",
      fetchStatus: "idle",
      isFetching: false,
      refetch: vi.fn(),
    } as unknown as ReturnType<typeof hooks.useMe>);
    vi.mocked(hooks.useRequestMagicLink).mockReturnValue({
      mutate: mockMutate,
      isPending: false,
      isSuccess: false,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "idle",
    } as unknown as ReturnType<typeof hooks.useRequestMagicLink>);
  });

  it("renders login form with title and subtitle", () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });
    render(<LoginPage />, { wrapper });

    expect(screen.getByText("FluxVale")).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: "Sign in" })).toBeInTheDocument();
    expect(screen.getByText("Enter your email to continue")).toBeInTheDocument();
  });

  it("renders email input with placeholder", () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    expect(emailInput).toBeInTheDocument();
    expect(emailInput).toHaveAttribute("type", "email");
  });

  it("submits form with email when clicking continue", async () => {
    const user = userEvent.setup();
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [{ path: "/login", element: <LoginPage /> }],
    });
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    await user.type(emailInput, "test@example.com");

    const submitButton = screen.getByRole("button", { name: /continue/i });
    await user.click(submitButton);

    await waitFor(() => {
      expect(mockMutate).toHaveBeenCalledWith("test@example.com", expect.any(Object));
    });
  });

  it("shows loading state while submitting", () => {
    vi.mocked(hooks.useRequestMagicLink).mockReturnValue({
      mutate: mockMutate,
      isPending: true,
      isSuccess: false,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "pending",
    } as unknown as ReturnType<typeof hooks.useRequestMagicLink>);

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [{ path: "/login", element: <LoginPage /> }],
    });
    render(<LoginPage />, { wrapper });

    expect(screen.getByText("Sending...")).toBeInTheDocument();
  });

  it("shows success message after submitting", async () => {
    // Setup mock to capture the onSuccess callback
    let capturedOnSuccess: (() => void) | undefined;
    vi.mocked(hooks.useRequestMagicLink).mockReturnValue({
      mutate: vi.fn((_email: string, options?: { onSuccess?: () => void }) => {
        capturedOnSuccess = options?.onSuccess;
      }),
      isPending: false,
      isSuccess: false,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "idle",
    } as unknown as ReturnType<typeof hooks.useRequestMagicLink>);

    const user = userEvent.setup();
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [{ path: "/login", element: <LoginPage /> }],
    });
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    await user.type(emailInput, "test@example.com");

    const submitButton = screen.getByRole("button", { name: /continue/i });
    await user.click(submitButton);

    // Trigger the onSuccess callback
    await waitFor(() => {
      expect(capturedOnSuccess).toBeDefined();
    });

    // Now call the captured onSuccess callback
    if (capturedOnSuccess) {
      capturedOnSuccess();
    }

    await waitFor(() => {
      expect(screen.getByText("Check your email")).toBeInTheDocument();
    });

    expect(screen.getByText(/We've sent a magic link/i)).toBeInTheDocument();
  });

  it("shows error message on failure", () => {
    const error = new Error("Network error");
    vi.mocked(hooks.useRequestMagicLink).mockReturnValue({
      mutate: mockMutate,
      isPending: false,
      isSuccess: false,
      isError: true,
      error: error,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "error",
    } as unknown as ReturnType<typeof hooks.useRequestMagicLink>);

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [{ path: "/login", element: <LoginPage /> }],
    });
    render(<LoginPage />, { wrapper });

    expect(screen.getByText("Network error")).toBeInTheDocument();
  });

  it("does not submit with invalid email format", async () => {
    const user = userEvent.setup();
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [{ path: "/login", element: <LoginPage /> }],
    });
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    await user.type(emailInput, "no-at-sign");

    const submitButton = screen.getByRole("button", { name: /continue/i });
    await user.click(submitButton);

    expect(mockMutate).not.toHaveBeenCalled();
  });
});
