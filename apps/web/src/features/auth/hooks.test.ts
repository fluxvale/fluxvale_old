import { describe, it, expect, vi, beforeEach } from "vitest";
import { renderHook, waitFor } from "@testing-library/react";
import { useNavigate } from "react-router-dom";
import { useRequireAuth } from "./hooks";
import * as apiHooks from "@/api/hooks";
import { createWrapper, createMockMe } from "@/test/utils";
import type { User } from "@/api/client";

// Mock react-router-dom's useNavigate
vi.mock("react-router-dom", async () => {
  const actual = await vi.importActual<typeof import("react-router-dom")>("react-router-dom");
  return {
    ...actual,
    useNavigate: vi.fn(),
  };
});

describe("useRequireAuth", () => {
  const mockNavigate = vi.fn();

  beforeEach(() => {
    vi.clearAllMocks();
    vi.mocked(useNavigate).mockReturnValue(mockNavigate);
  });

  it("returns isBlocked=true during loading", () => {
    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: undefined,
        isLoading: true,
        isSuccess: false,
        status: "pending",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    expect(result.current.isBlocked).toBe(true);
    expect(result.current.isAuthenticated).toBe(false);
    expect(result.current.isError).toBe(false);
  });

  it("returns user and isAuthenticated=true when logged in", () => {
    const mockUser: User = {
      id: "user-123",
      email: "test@example.com",
      confirmed_at: "2024-01-01T00:00:00Z",
      last_sign_in_at: "2024-01-15T00:00:00Z",
    };

    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: mockUser,
        isLoading: false,
        isSuccess: true,
        status: "success",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    expect(result.current.user).toEqual(mockUser);
    expect(result.current.isAuthenticated).toBe(true);
    expect(result.current.isBlocked).toBe(false);
    expect(result.current.isError).toBe(false);
    expect(mockNavigate).not.toHaveBeenCalled();
  });

  it("redirects to /login when user is null (not authenticated)", async () => {
    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: null,
        isLoading: false,
        isSuccess: true,
        status: "success",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    // Should be blocked during the redirect
    expect(result.current.isBlocked).toBe(true);
    expect(result.current.user).toBeNull();

    // Wait for the navigate effect to fire
    await waitFor(() => {
      expect(mockNavigate).toHaveBeenCalledWith("/login", { replace: true });
    });
  });

  it("does NOT redirect on network errors (Review 10 fix)", async () => {
    const mockError = new Error("Network error: Failed to fetch");

    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: undefined,
        isLoading: false,
        isSuccess: false,
        isError: true,
        error: mockError,
        status: "error",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    // Critical: should NOT be blocked on error - let the UI handle it
    expect(result.current.isBlocked).toBe(false);
    expect(result.current.isError).toBe(true);
    expect(result.current.error).toBe(mockError);
    expect(result.current.user).toBeUndefined();

    // Wait to ensure navigate is NOT called
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(mockNavigate).not.toHaveBeenCalled();
  });

  it("exposes isError and error fields for error handling", () => {
    const mockError = new Error("API Error");

    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: undefined,
        isLoading: false,
        isSuccess: false,
        isError: true,
        error: mockError,
        status: "error",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    expect(result.current.isError).toBe(true);
    expect(result.current.error).toBe(mockError);
  });

  it("isBlocked is false during error state", () => {
    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: undefined,
        isLoading: false,
        isSuccess: false,
        isError: true,
        error: new Error("Network error"),
        status: "error",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    // Error state should NOT block - let the UI handle it
    expect(result.current.isBlocked).toBe(false);
    expect(result.current.isError).toBe(true);
  });

  it("returns isAuthenticated=false when user is null", () => {
    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: null,
        isLoading: false,
        isSuccess: true,
        status: "success",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    expect(result.current.isAuthenticated).toBe(false);
    expect(result.current.user).toBeNull();
  });

  it("returns isAuthenticated=false when user is undefined (error state)", () => {
    vi.spyOn(apiHooks, "useMe").mockReturnValue(
      createMockMe({
        data: undefined,
        isLoading: false,
        isSuccess: false,
        isError: true,
        error: new Error("Network error"),
        status: "error",
      })
    );

    const { result } = renderHook(() => useRequireAuth(), {
      wrapper: createWrapper().wrapper,
    });

    expect(result.current.isAuthenticated).toBe(false);
    expect(result.current.isError).toBe(true);
  });
});
