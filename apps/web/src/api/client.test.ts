import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { apiFetch, apiFetchVoid, ApiError, api } from "./client";

// Store original fetch
const originalFetch = (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch;

// Helper to create mock headers
function createMockHeaders(contentType = "application/json") {
  return {
    get: (name: string) => (name.toLowerCase() === "content-type" ? contentType : null),
  };
}

describe("ApiError", () => {
  it("creates error with status and data", () => {
    const error = new ApiError("Not found", 404, { message: "Resource not found" });

    expect(error.message).toBe("Not found");
    expect(error.status).toBe(404);
    expect(error.data).toEqual({ message: "Resource not found" });
    expect(error.name).toBe("ApiError");
  });
});

describe("apiFetch", () => {
  const mockFetch = vi.fn();

  beforeEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = mockFetch as typeof fetch;
    mockFetch.mockClear();
  });

  afterEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = originalFetch;
  });

  it("should be defined", () => {
    expect(apiFetch).toBeDefined();
  });

  it("makes request with correct headers and credentials", async () => {
    const mockData = { data: { id: "1", email: "test@example.com" } };
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders(),
      json: () => Promise.resolve(mockData),
    });

    const result = await apiFetch("/me");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/me",
      expect.objectContaining({
        // Default to standard JSON for auth endpoints (not JSON:API)
        headers: {
          Accept: "application/json",
          "X-Requested-With": "XMLHttpRequest",
        },
        credentials: "include",
      })
    );
    expect(result).toEqual(mockData);
  });

  it("includes Content-Type header when request has a body", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders(),
      json: () => Promise.resolve({ status: "ok" }),
    });

    await apiFetch("/auth/magic-link", {
      method: "POST",
      body: JSON.stringify({ email: "test@example.com" }),
    });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/auth/magic-link",
      expect.objectContaining({
        // Auth endpoints use standard JSON, not JSON:API content-type
        headers: {
          Accept: "application/json",
          "Content-Type": "application/json",
          "X-Requested-With": "XMLHttpRequest",
        },
      })
    );
  });

  it("throws ApiError on non-ok response", async () => {
    const errorData = { message: "Unauthorized" };
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 401,
      headers: createMockHeaders(),
      json: () => Promise.resolve(errorData),
    });

    await expect(apiFetch("/me")).rejects.toThrow(ApiError);

    // Reset mock for second assertion
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 401,
      headers: createMockHeaders(),
      json: () => Promise.resolve(errorData),
    });
    await expect(apiFetch("/me")).rejects.toThrow("Unauthorized");
  });

  it("throws ApiError on unexpected 204 response", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 204,
      headers: createMockHeaders(),
    });

    await expect(apiFetch("/me")).rejects.toThrow(ApiError);

    // Reset mock for second assertion
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 204,
      headers: createMockHeaders(),
    });
    await expect(apiFetch("/me")).rejects.toThrow("Unexpected empty response from server");
  });

  describe("apiFetchVoid", () => {
    it("handles 204 No Content response without throwing", async () => {
      mockFetch.mockResolvedValueOnce({
        ok: true,
        status: 204,
        headers: createMockHeaders(),
      });

      const result = await apiFetchVoid("/auth/logout");
      expect(result).toBeUndefined();
    });
  });

  it("handles JSON parse error on failed response", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 500,
      headers: createMockHeaders(),
      json: () => Promise.reject(new Error("Parse error")),
    });

    await expect(apiFetch("/test")).rejects.toThrow(ApiError);

    // Reset mock for second assertion
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 500,
      headers: createMockHeaders(),
      json: () => Promise.reject(new Error("Parse error")),
    });
    await expect(apiFetch("/test")).rejects.toThrow("API error: 500");
  });
});

describe("api.auth", () => {
  const mockFetch = vi.fn();

  beforeEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = mockFetch as typeof fetch;
    mockFetch.mockClear();
  });

  afterEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = originalFetch;
  });

  describe("me", () => {
    it("fetches current user", async () => {
      const userData = {
        data: {
          id: "user-1",
          email: "test@example.com",
          confirmed_at: null,
          last_sign_in_at: "2026-04-10T10:00:00Z",
        },
      };
      mockFetch.mockResolvedValueOnce({
        ok: true,
        status: 200,
        headers: createMockHeaders(),
        json: () => Promise.resolve(userData),
      });

      const result = await api.auth.me();

      expect(mockFetch).toHaveBeenCalledWith(
        "/api/me",
        expect.objectContaining({
          headers: expect.any(Object),
          credentials: "include",
        })
      );
      expect(result).toEqual(userData);
    });
  });

  describe("requestMagicLink", () => {
    it("sends POST request with email", async () => {
      mockFetch.mockResolvedValueOnce({
        ok: true,
        status: 200,
        headers: createMockHeaders(),
        json: () => Promise.resolve({ status: "ok" }),
      });

      await api.auth.requestMagicLink("test@example.com");

      expect(mockFetch).toHaveBeenCalledWith(
        "/api/auth/magic-link",
        expect.objectContaining({
          method: "POST",
          body: JSON.stringify({ email: "test@example.com" }),
        })
      );
    });
  });

  describe("verifyMagicLink", () => {
    it("sends POST request with token", async () => {
      mockFetch.mockResolvedValueOnce({
        ok: true,
        status: 200,
        headers: createMockHeaders(),
        json: () =>
          Promise.resolve({
            user: {
              id: "user-1",
              email: "test@example.com",
            },
          }),
      });

      await api.auth.verifyMagicLink("token123");

      expect(mockFetch).toHaveBeenCalledWith(
        "/api/auth/verify",
        expect.objectContaining({
          method: "POST",
          body: JSON.stringify({ token: "token123" }),
        })
      );
    });
  });

  describe("logout", () => {
    it("sends POST request to logout endpoint", async () => {
      mockFetch.mockResolvedValueOnce({
        ok: true,
        status: 204,
        headers: createMockHeaders(),
      });

      await api.auth.logout();

      expect(mockFetch).toHaveBeenCalledWith(
        "/api/auth/logout",
        expect.objectContaining({
          method: "POST",
        })
      );
    });
  });
});
