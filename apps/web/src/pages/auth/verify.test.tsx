import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import { VerifyPage } from "./verify";
import * as client from "@/api/client";
import { createWrapper } from "@/test/utils";

vi.mock("@/api/client", async (importOriginal) => {
  const actual = await importOriginal<typeof import("@/api/client")>();
  return {
    ...actual,
    api: {
      ...actual.api,
      auth: {
        ...actual.api.auth,
        verifyMagicLink: vi.fn(),
      },
    },
  };
});

const mockVerify = vi.mocked(client.api.auth.verifyMagicLink);

describe("VerifyPage", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("shows loading state when verifying", async () => {
    // Keep pending forever
    mockVerify.mockImplementation(() => new Promise(() => {}));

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
    mockVerify.mockImplementation(() => new Promise(() => {}));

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
      expect(mockVerify).toHaveBeenCalledWith("valid-token");
    });
  });

  it("shows error state on verification failure", async () => {
    mockVerify.mockRejectedValue(new Error("Invalid token"));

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
    mockVerify.mockRejectedValue(new Error("Expired token"));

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

  it("navigates to dashboard on successful verification", async () => {
    mockVerify.mockResolvedValue({
      user: {
        id: "user-123",
        email: "test@example.com",
        confirmed_at: null,
        last_sign_in_at: null,
      },
    });

    const { wrapper } = createWrapper({
      router: { initialEntries: ["/auth/verify?token=valid-token"] },
      routes: [
        { path: "/auth/verify", element: <VerifyPage /> },
        { path: "/", element: <div>Dashboard</div> },
        { path: "/login", element: <div>Login</div> },
      ],
    });
    render(<VerifyPage />, { wrapper });

    // Should navigate to dashboard after successful verification
    await waitFor(() => {
      expect(screen.getByText("Dashboard")).toBeInTheDocument();
    });
  });
});
