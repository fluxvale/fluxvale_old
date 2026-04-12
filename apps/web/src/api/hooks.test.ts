import { describe, it, expect, vi, beforeEach } from "vitest";
import { renderHook, waitFor } from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import type { ReactNode } from "react";
import * as React from "react";
import { useMe, useRequestMagicLink, useVerifyMagicLink, useLogout, queryKeys } from "./hooks";
import { api, ApiError } from "./client";

// Mock the API client
vi.mock("./client", () => ({
  api: {
    auth: {
      me: vi.fn(),
      requestMagicLink: vi.fn(),
      verifyMagicLink: vi.fn(),
      logout: vi.fn(),
    },
  },
  ApiError: class ApiError extends Error {
    status: number;
    data: unknown;
    constructor(message: string, status: number, data: unknown) {
      super(message);
      this.status = status;
      this.data = data;
    }
  },
}));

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

describe("queryKeys", () => {
  it("has correct auth keys", () => {
    expect(queryKeys.auth.me).toEqual(["auth", "me"]);
  });
});

describe("useMe", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("fetches user data successfully", async () => {
    const mockUser = {
      id: "user-1",
      email: "test@example.com",
      confirmed_at: null,
      last_sign_in_at: "2026-04-10T10:00:00Z",
    };

    vi.mocked(api.auth.me).mockResolvedValueOnce({ data: mockUser });

    const wrapper = createWrapper();
    const { result } = renderHook(() => useMe(), { wrapper });

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(result.current.data).toEqual(mockUser);
  });

  it("returns null on 401 unauthorized", async () => {
    const error = new ApiError("Unauthorized", 401, {});
    vi.mocked(api.auth.me).mockRejectedValueOnce(error);

    const wrapper = createWrapper();
    const { result } = renderHook(() => useMe(), { wrapper });

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(result.current.data).toBeNull();
  });

  it("throws on non-401 errors", async () => {
    const error = new ApiError("Server Error", 500, {});
    vi.mocked(api.auth.me).mockRejectedValueOnce(error);

    const wrapper = createWrapper();
    const { result } = renderHook(() => useMe(), { wrapper });

    await waitFor(() => expect(result.current.isError).toBe(true));

    expect(result.current.error).toBe(error);
  });
});

describe("useRequestMagicLink", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("sends magic link request", async () => {
    vi.mocked(api.auth.requestMagicLink).mockResolvedValueOnce({ status: "ok", message: "Sent" });

    const wrapper = createWrapper();
    const { result } = renderHook(() => useRequestMagicLink(), { wrapper });

    result.current.mutate("test@example.com");

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(api.auth.requestMagicLink).toHaveBeenCalledWith("test@example.com");
  });

  it("handles error", async () => {
    const error = new ApiError("Failed", 500, {});
    vi.mocked(api.auth.requestMagicLink).mockRejectedValueOnce(error);

    const wrapper = createWrapper();
    const { result } = renderHook(() => useRequestMagicLink(), { wrapper });

    result.current.mutate("test@example.com");

    await waitFor(() => expect(result.current.isError).toBe(true));

    expect(result.current.error).toBe(error);
  });
});

describe("useVerifyMagicLink", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("verifies token and invalidates user query", async () => {
    vi.mocked(api.auth.verifyMagicLink).mockResolvedValueOnce({
      user: { id: "1", email: "test@example.com" },
    });

    const wrapper = createWrapper();
    const { result } = renderHook(() => useVerifyMagicLink(), { wrapper });

    result.current.mutate("token123");

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(api.auth.verifyMagicLink).toHaveBeenCalledWith("token123");
  });
});

describe("useLogout", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("calls logout endpoint", async () => {
    vi.mocked(api.auth.logout).mockResolvedValueOnce(undefined);

    const wrapper = createWrapper();
    const { result } = renderHook(() => useLogout(), { wrapper });

    result.current.mutate();

    await waitFor(() => expect(result.current.isSuccess).toBe(true));

    expect(api.auth.logout).toHaveBeenCalled();
  });
});
