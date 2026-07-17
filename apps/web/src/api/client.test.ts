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

    await apiFetch("/auth/logout", {
      method: "POST",
      body: JSON.stringify({}),
    });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/auth/logout",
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

  it("preserves caller-provided Content-Type header", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: { id: "1" } }),
    });

    await apiFetch("/json/pods", {
      method: "POST",
      headers: {
        "Content-Type": "application/vnd.api+json",
        Accept: "application/vnd.api+json",
      },
      body: JSON.stringify({ data: { type: "pod" } }),
    });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods",
      expect.objectContaining({
        headers: expect.objectContaining({
          "Content-Type": "application/vnd.api+json",
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("uses default Content-Type when caller does not specify", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders(),
      json: () => Promise.resolve({ data: { id: "1" } }),
    });

    await apiFetch("/auth/logout", {
      method: "POST",
      body: JSON.stringify({}),
    });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/auth/logout",
      expect.objectContaining({
        headers: expect.objectContaining({
          "Content-Type": "application/json",
          Accept: "application/json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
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

  it("prefixes attribute field name from JSON:API error source pointer", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 422,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          errors: [{ detail: "is required", source: { pointer: "/data/attributes/user_id" } }],
        }),
    });

    await expect(apiFetch("/json/pods")).rejects.toThrow("user_id is required");
  });

  it("prefixes relationship field name from JSON:API error source pointer", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 422,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          errors: [{ detail: "must exist", source: { pointer: "/data/relationships/cluster" } }],
        }),
    });

    await expect(apiFetch("/json/pods")).rejects.toThrow("cluster must exist");
  });

  it("falls back to bare detail when source pointer is absent", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 422,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          errors: [{ detail: "is invalid" }],
        }),
    });

    await expect(apiFetch("/json/pods")).rejects.toThrow("is invalid");
  });

  it("falls back to bare detail for non-field pointers", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 422,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          errors: [{ detail: "Resource validation failed", source: { pointer: "/data" } }],
        }),
    });

    await expect(apiFetch("/json/pods")).rejects.toThrow("Resource validation failed");
  });

  it("ignores non-string source.pointer values", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 422,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          errors: [{ detail: "is invalid", source: { pointer: 42 } }],
        }),
    });

    await expect(apiFetch("/json/pods")).rejects.toThrow("is invalid");
  });

  it("does not prefix field name when detail falls back to generic status message", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: false,
      status: 422,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          errors: [{ source: { pointer: "/data/attributes/user_id" } }],
        }),
    });

    await expect(apiFetch("/json/pods")).rejects.toThrow("API error: 422");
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

  describe("logout", () => {
    it("sends POST request to logout endpoint and returns response body", async () => {
      mockFetch.mockResolvedValueOnce({
        ok: true,
        status: 200,
        headers: createMockHeaders("application/json"),
        json: () => Promise.resolve({}),
      });

      const result = await api.auth.logout();

      expect(mockFetch).toHaveBeenCalledWith(
        "/api/auth/logout",
        expect.objectContaining({
          method: "POST",
        })
      );
      expect(result).toEqual({});
    });
  });
});

describe("api.pods", () => {
  const mockFetch = vi.fn();

  beforeEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = mockFetch as typeof fetch;
    mockFetch.mockClear();
  });

  afterEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = originalFetch;
  });

  it("sends JSON:API headers for pod list", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: [] }),
    });

    await api.pods.list();

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod get", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: {
              name: "Test Pod",
              image: "nginx:alpine",
              status: "running",
            },
          },
        }),
    });

    await api.pods.get("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod create", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 201,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: { name: "Test Pod", image: "nginx:alpine", status: "pending" },
          },
        }),
    });

    await api.pods.create({
      name: "Test Pod",
      image: "nginx:alpine",
      port: 80,
      cpu_cores: 0.5,
      memory_mb: 256,
      storage_gb: 0,
      cluster_id: "cluster-1",
    });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods",
      expect.objectContaining({
        method: "POST",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod update", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: { name: "Updated Pod", image: "nginx:alpine", status: "running" },
          },
        }),
    });

    await api.pods.update("pod-1", {
      name: "Updated Pod",
      image: "nginx:alpine",
      port: 80,
      cpu_cores: 0.5,
      memory_mb: 256,
      storage_gb: 0,
    });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1",
      expect.objectContaining({
        method: "PATCH",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod delete", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 204,
      headers: createMockHeaders(),
    });

    await api.pods.delete("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1",
      expect.objectContaining({
        method: "DELETE",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod deploy", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: { name: "Test Pod", image: "nginx:alpine", status: "deploying" },
          },
        }),
    });

    await api.pods.deploy("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1/deploy",
      expect.objectContaining({
        method: "PATCH",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod stop", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: { name: "Test Pod", image: "nginx:alpine", status: "stopped" },
          },
        }),
    });

    await api.pods.stop("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1/stop",
      expect.objectContaining({
        method: "PATCH",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod start", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: { name: "Test Pod", image: "nginx:alpine", status: "running" },
          },
        }),
    });

    await api.pods.start("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1/start",
      expect.objectContaining({
        method: "PATCH",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("sends JSON:API headers for pod destroy-k8s", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: {
            id: "pod-1",
            type: "pod",
            attributes: { name: "Test Pod", image: "nginx:alpine", status: "pending" },
          },
        }),
    });

    await api.pods.destroyK8s("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/pods/pod-1/destroy-k8s",
      expect.objectContaining({
        method: "PATCH",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });
});

describe("api.clusters", () => {
  const mockFetch = vi.fn();

  beforeEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = mockFetch as typeof fetch;
    mockFetch.mockClear();
  });

  afterEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = originalFetch;
  });

  it("sends JSON:API headers for cluster list", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: [
            {
              id: "cluster-1",
              type: "cluster",
              attributes: { name: "Local Cluster", region: "local" },
            },
          ],
        }),
    });

    await api.clusters.list();

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/clusters",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });
});

describe("api.catalog", () => {
  const mockFetch = vi.fn();

  beforeEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = mockFetch as typeof fetch;
    mockFetch.mockClear();
  });

  afterEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = originalFetch;
  });

  it("apps.list requests apps with category,app_versions includes", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: [], included: [] }),
    });

    await api.catalog.apps.list();

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/apps?include=category,app_versions",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("apps.get requests a single app with includes", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: { id: "app-1", type: "app", attributes: { name: "Nginx" } },
        }),
    });

    await api.catalog.apps.get("app-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/apps/app-1?include=category,app_versions",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
        }),
      })
    );
  });

  it("categories.list requests categories", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: [] }),
    });

    await api.catalog.categories.list();

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/categories",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
        }),
      })
    );
  });

  it("appVersions.list requests app-versions", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: [] }),
    });

    await api.catalog.appVersions.list();

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/app-versions",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
        }),
      })
    );
  });
});

describe("api.domains", () => {
  const mockFetch = vi.fn();

  beforeEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = mockFetch as typeof fetch;
    mockFetch.mockClear();
  });

  afterEach(() => {
    (globalThis as typeof globalThis & { fetch: typeof fetch }).fetch = originalFetch;
  });

  it("list requests domains with pod_id filter", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: [] }),
    });

    await api.domains.list("pod-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/domains?filter[pod_id]=pod-1",
      expect.objectContaining({
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "X-Requested-With": "XMLHttpRequest",
        }),
      })
    );
  });

  it("list omits the filter when no pod id is given", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () => Promise.resolve({ data: [] }),
    });

    await api.domains.list();

    expect(mockFetch).toHaveBeenCalledWith("/api/json/domains", expect.any(Object));
  });

  it("create posts a domain resource with JSON:API headers", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 201,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: { id: "dom-1", type: "domain", attributes: { name: "x" } },
        }),
    });

    await api.domains.create({ name: "myapp.example.com", pod_id: "pod-1" });

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/domains",
      expect.objectContaining({
        method: "POST",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
        }),
        body: JSON.stringify({
          data: { type: "domain", attributes: { name: "myapp.example.com", pod_id: "pod-1" } },
        }),
      })
    );
  });

  it("delete sends a DELETE request", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 204,
      headers: createMockHeaders(),
    });

    await api.domains.delete("dom-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/domains/dom-1",
      expect.objectContaining({
        method: "DELETE",
        headers: expect.objectContaining({ Accept: "application/vnd.api+json" }),
      })
    );
  });

  it("verify PATCHes the verify endpoint with no attributes", async () => {
    mockFetch.mockResolvedValueOnce({
      ok: true,
      status: 200,
      headers: createMockHeaders("application/vnd.api+json"),
      json: () =>
        Promise.resolve({
          data: { id: "dom-1", type: "domain", attributes: { status: "verified" } },
        }),
    });

    await api.domains.verify("dom-1");

    expect(mockFetch).toHaveBeenCalledWith(
      "/api/json/domains/dom-1/verify",
      expect.objectContaining({
        method: "PATCH",
        headers: expect.objectContaining({
          Accept: "application/vnd.api+json",
          "Content-Type": "application/vnd.api+json",
        }),
        body: JSON.stringify({ data: { type: "domain", id: "dom-1" } }),
      })
    );
  });
});
