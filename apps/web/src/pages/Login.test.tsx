import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, fireEvent, waitFor } from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import type { ReactNode } from "react";
import * as React from "react";
import { LoginPage } from "./Login";
import * as hooks from "../api/hooks";

// Mock the hooks module
vi.mock("../api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../api/hooks")>();
  return {
    ...actual,
    useRequestMagicLink: vi.fn(),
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
    return React.createElement(QueryClientProvider, { client: queryClient }, children);
  };
};

describe("LoginPage", () => {
  const mockMutate = vi.fn();

  beforeEach(() => {
    vi.clearAllMocks();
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
    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    expect(screen.getByText("FluxVale")).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: "Sign in" })).toBeInTheDocument();
    expect(screen.getByText("Enter your email to continue")).toBeInTheDocument();
  });

  it("renders email input with placeholder", () => {
    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    expect(emailInput).toBeInTheDocument();
    expect(emailInput).toHaveAttribute("type", "email");
  });

  it("submits form with email when clicking continue", async () => {
    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    fireEvent.change(emailInput, { target: { value: "test@example.com" } });

    const submitButton = screen.getByRole("button", { name: /continue/i });
    fireEvent.click(submitButton);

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

    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    expect(screen.getByText("Sending...")).toBeInTheDocument();
  });

  it.skip("shows success message after submitting", () => {
    vi.mocked(hooks.useRequestMagicLink).mockReturnValue({
      mutate: mockMutate,
      isPending: false,
      isSuccess: true,
      isError: false,
      error: null,
      reset: vi.fn(),
      mutateAsync: vi.fn(),
      status: "success",
    } as unknown as ReturnType<typeof hooks.useRequestMagicLink>);

    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    // In success state, the AuthLayout renders the children directly without form
    expect(screen.getByText("Check your email")).toBeInTheDocument();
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

    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    expect(screen.getByText("Network error")).toBeInTheDocument();
  });

  it.skip("validates email format", async () => {
    const wrapper = createWrapper();
    render(<LoginPage />, { wrapper });

    const emailInput = screen.getByPlaceholderText("you@company.com");
    fireEvent.change(emailInput, { target: { value: "invalid-email" } });

    const submitButton = screen.getByRole("button", { name: /continue/i });
    fireEvent.click(submitButton);

    await waitFor(() => {
      expect(screen.getByText(/Please enter a valid email/i)).toBeInTheDocument();
    });

    expect(mockMutate).not.toHaveBeenCalled();
  });
});
