import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { render, screen, waitFor, fireEvent } from "@testing-library/react";
import { LoginPage } from "./login";
import * as hooks from "@/api/hooks";
import * as client from "@/api/client";
import { createWrapper } from "@/test/utils";

vi.mock("@/api/hooks", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/hooks")>();
  return {
    ...actual,
    useMe: vi.fn(),
  };
});

vi.mock("@/api/auth-config", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/auth-config")>();
  return {
    ...actual,
    get isDevAuth() {
      return devAuthEnabled;
    },
  };
});

let devAuthEnabled = true;

describe("LoginPage (OIDC mode)", () => {
  const originalLocation = window.location;

  beforeEach(() => {
    vi.clearAllMocks();
    devAuthEnabled = false;
    Object.defineProperty(window, "location", {
      writable: true,
      value: { href: "" },
    });
  });

  afterEach(() => {
    devAuthEnabled = true;
    Object.defineProperty(window, "location", {
      writable: true,
      value: originalLocation,
    });
  });

  function mockUnauthenticated(initialEntry = "/login") {
    const { wrapper } = createWrapper({
      router: { initialEntries: [initialEntry] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });
    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
      isSuccess: true,
      status: "success" as const,
    } as never);
    return wrapper;
  }

  it("auto-redirects to OIDC endpoint when unauthenticated with no error", async () => {
    render(<LoginPage />, { wrapper: mockUnauthenticated() });

    await waitFor(() => {
      expect(window.location.href).toBe("/auth/user/authentik");
    });
  });

  it("does not redirect during transient refetch (isSuccess false)", () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });

    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
      isSuccess: false,
      isFetching: true,
      status: "pending" as const,
    } as never);

    render(<LoginPage />, { wrapper });

    expect(window.location.href).toBe("");
  });

  it("shows error message when error query param is present", () => {
    render(<LoginPage />, { wrapper: mockUnauthenticated("/login?error=auth_failed") });

    expect(screen.getByText("Authentication failed. Please try again.")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: /try again/i })).toHaveAttribute(
      "href",
      "/auth/user/authentik"
    );
  });

  it("shows session expired message for session_expired error", () => {
    render(<LoginPage />, {
      wrapper: mockUnauthenticated("/login?error=session_expired"),
    });

    expect(screen.getByText("Your session has expired. Please sign in again.")).toBeInTheDocument();
  });

  it("shows generic message for unknown error codes", () => {
    render(<LoginPage />, {
      wrapper: mockUnauthenticated("/login?error=unknown"),
    });

    expect(screen.getByText("An error occurred. Please try again.")).toBeInTheDocument();
  });

  it("does not redirect to OIDC when error is present", () => {
    render(<LoginPage />, { wrapper: mockUnauthenticated("/login?error=auth_failed") });

    expect(window.location.href).toBe("");
  });

  it("strips error query param from URL on initial render", () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login?error=auth_failed"] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });
    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
      isSuccess: true,
      status: "success" as const,
    } as never);

    const { container } = render(<LoginPage />, { wrapper });

    expect(screen.getByText("Authentication failed. Please try again.")).toBeInTheDocument();
    expect(container.querySelector("input[name='error']")).toBeNull();
  });

  it("shows spinner while checking auth", () => {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [{ path: "/login", element: <LoginPage /> }],
    });

    vi.mocked(hooks.useMe).mockReturnValue({
      data: undefined,
      isLoading: true,
      isSuccess: false,
      status: "pending" as const,
    } as never);

    render(<LoginPage />, { wrapper });

    expect(screen.getByRole("status")).toBeInTheDocument();
  });
});

describe("LoginPage dev mode", () => {
  const originalLocation = window.location;

  beforeEach(() => {
    vi.clearAllMocks();
    devAuthEnabled = true;
    Object.defineProperty(window, "location", {
      writable: true,
      value: { href: "" },
    });

    vi.spyOn(client.api.auth, "devLogin").mockResolvedValue({
      data: { id: "dev-1", email: "dev@fluxvale.com", confirmed_at: null, last_sign_in_at: null },
    });
  });

  afterEach(() => {
    devAuthEnabled = false;
    Object.defineProperty(window, "location", {
      writable: true,
      value: originalLocation,
    });
    vi.restoreAllMocks();
  });

  function mockDevUnauthenticated() {
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });
    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
      isSuccess: true,
      status: "success" as const,
      refetch: vi.fn(),
    } as never);
    return wrapper;
  }

  it("calls devLogin in dev mode instead of OIDC redirect", async () => {
    const refetch = vi.fn();
    const { wrapper } = createWrapper({
      router: { initialEntries: ["/login"] },
      routes: [
        { path: "/login", element: <LoginPage /> },
        { path: "/", element: <div>Dashboard</div> },
      ],
    });
    vi.mocked(hooks.useMe).mockReturnValue({
      data: null,
      isLoading: false,
      isSuccess: true,
      status: "success" as const,
      refetch,
    } as never);

    render(<LoginPage />, { wrapper });

    await waitFor(() => {
      expect(client.api.auth.devLogin).toHaveBeenCalled();
    });

    expect(refetch).toHaveBeenCalled();
    expect(window.location.href).toBe("");
  });

  it("shows dev login error when devLogin rejects", async () => {
    vi.spyOn(client.api.auth, "devLogin").mockRejectedValue(new Error("fail"));

    render(<LoginPage />, { wrapper: mockDevUnauthenticated() });

    await waitFor(() => {
      expect(screen.getByText("Dev login failed. Is the backend running?")).toBeInTheDocument();
    });
  });

  it("retries dev login when retry button is clicked", async () => {
    vi.spyOn(client.api.auth, "devLogin")
      .mockRejectedValueOnce(new Error("fail"))
      .mockResolvedValueOnce({
        data: {
          id: "dev-1",
          email: "dev@fluxvale.com",
          confirmed_at: null,
          last_sign_in_at: null,
        },
      });

    render(<LoginPage />, { wrapper: mockDevUnauthenticated() });

    await waitFor(() => {
      expect(screen.getByText("Dev login failed. Is the backend running?")).toBeInTheDocument();
    });

    fireEvent.click(screen.getByRole("button", { name: /try again/i }));

    await waitFor(() => {
      expect(client.api.auth.devLogin).toHaveBeenCalledTimes(2);
    });
  });
});
