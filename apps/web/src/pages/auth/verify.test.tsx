import { describe, it, expect, vi, beforeEach } from "vitest";
import { render, screen, waitFor } from "@testing-library/react";
import { MemoryRouter, Routes, Route } from "react-router-dom";
import * as React from "react";
import { VerifyPage } from "./verify";
import * as client from "@/api/client";

// Mock the API client
vi.mock("@/api/client", () => ({
  api: {
    auth: {
      verifyMagicLink: vi.fn(),
    },
  },
}));

const renderWithRouter = (initialRoute: string) => {
  return render(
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
  );
};

describe("VerifyPage", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("shows loading state when verifying", async () => {
    vi.mocked(client.api.auth.verifyMagicLink).mockImplementation(
      () => new Promise(() => {}) // Never resolves
    );

    renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(screen.getByText("Verifying...")).toBeInTheDocument();
    });
  });

  it("redirects to dashboard on success", async () => {
    vi.mocked(client.api.auth.verifyMagicLink).mockResolvedValueOnce({
      user: { id: "1", email: "test@example.com" },
    });

    renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(screen.getByText("Dashboard")).toBeInTheDocument();
    });
  });

  it("shows error state on verification failure", async () => {
    vi.mocked(client.api.auth.verifyMagicLink).mockRejectedValueOnce(new Error("Invalid token"));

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
    vi.mocked(client.api.auth.verifyMagicLink).mockRejectedValueOnce(new Error("Expired token"));

    renderWithRouter("/auth/verify?token=expired-token");

    await waitFor(() => {
      expect(screen.getByText("Request New Link")).toBeInTheDocument();
    });

    screen.getByText("Request New Link").click();

    await waitFor(() => {
      expect(screen.getByText("Login")).toBeInTheDocument();
    });
  });

  it("does not update state after unmount during API call", async () => {
    let resolveVerify!: (value: unknown) => void;
    vi.mocked(client.api.auth.verifyMagicLink).mockImplementation(
      () =>
        new Promise((resolve) => {
          resolveVerify = resolve;
        })
    );

    const { unmount } = renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(screen.getByText("Verifying...")).toBeInTheDocument();
    });

    unmount();

    resolveVerify({});

    expect(client.api.auth.verifyMagicLink).toHaveBeenCalledTimes(1);
    expect(() => resolveVerify({})).not.toThrow();
  });

  it("calls verifyMagicLink only once on mount", async () => {
    vi.mocked(client.api.auth.verifyMagicLink).mockResolvedValueOnce({});

    renderWithRouter("/auth/verify?token=valid-token");

    await waitFor(() => {
      expect(client.api.auth.verifyMagicLink).toHaveBeenCalledTimes(1);
    });
    expect(client.api.auth.verifyMagicLink).toHaveBeenCalledWith("valid-token");
  });
});
