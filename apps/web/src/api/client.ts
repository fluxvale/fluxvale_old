import type {
  PodAttributes,
  CreatePodPayload,
  UpdatePodPayload,
  ClusterAttributes,
} from "./pod-types";
import type { AppAttributes, AppVersionAttributes, CategoryAttributes } from "./catalog-types";
import type { CreateDomainPayload, DomainAttributes } from "./domain-types";
import type { JsonApiResource } from "./jsonapi";

const API_BASE = "/api";
const REQUEST_TIMEOUT_MS = 10000; // 10 seconds - standard for API calls
const JSON_API_CONTENT_TYPE = "application/vnd.api+json";

export type JsonApiPod = JsonApiResource<Omit<PodAttributes, "id">>;
type JsonApiCluster = JsonApiResource<Omit<ClusterAttributes, "id">>;
type JsonApiApp = JsonApiResource<Omit<AppAttributes, "id">>;
type JsonApiCategory = JsonApiResource<Omit<CategoryAttributes, "id">>;
type JsonApiAppVersion = JsonApiResource<Omit<AppVersionAttributes, "id">>;
type JsonApiDomain = JsonApiResource<Omit<DomainAttributes, "id">>;

/** Response shape for a JSON:API compound document (data + included). */
export interface JsonApiResponse<T> {
  data: T;
  included?: JsonApiResource<unknown>[];
}

export class ApiError extends Error {
  status: number;
  data: unknown;

  constructor(message: string, status: number, data: unknown) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.data = data;
  }
}

/**
 * Execute an HTTP request and return the response body.
 * For endpoints that expect a 204 No Content response, use `apiFetchVoid` instead.
 */
export async function apiFetch<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
  const response = await executeRequest(endpoint, options);

  if (response.status === 204) {
    throw new ApiError("Unexpected empty response from server", 204, {});
  }

  const contentType = response.headers.get("content-type");
  const isJson =
    contentType?.includes("application/json") || contentType?.includes("application/vnd.api+json");

  if (!isJson) {
    throw new ApiError(
      `Unexpected response format: expected JSON, got ${contentType || "unknown"}`,
      response.status,
      {}
    );
  }

  return response.json();
}

/**
 * Execute an HTTP request for endpoints that return 204 No Content.
 * Returns void - use for logout, delete operations, etc.
 *
 * Note: `executeRequest` already validates `response.ok` and throws on non-2xx status,
 * so no additional validation is needed here.
 */
export async function apiFetchVoid(endpoint: string, options: RequestInit = {}): Promise<void> {
  await executeRequest(endpoint, options);
}

/**
 * Extract a human-readable field name from a JSON:API error `source.pointer`.
 * Pointers look like `/data/attributes/user_id` or `/data/relationships/cluster`.
 * Returns the trailing segment (e.g. `user_id`) for attribute/relationship
 * pointers, or `undefined` for pointers that don't target a specific field
 * (e.g. `/data`, `/data/attributes`).
 */
function extractFieldName(pointer: unknown): string | undefined {
  if (typeof pointer !== "string") return undefined;
  const match = pointer.match(/^\/data\/(?:attributes|relationships)\/([^/]+)$/);
  return match?.[1];
}

/**
 * Core request execution with timeout, header management, and error handling.
 */
async function executeRequest(endpoint: string, options: RequestInit): Promise<Response> {
  const url = `${API_BASE}${endpoint}`;
  const hasBody = options.body != null;

  // Set up request timeout using AbortController
  const timeoutController = new AbortController();
  const timeoutId = setTimeout(() => timeoutController.abort(), REQUEST_TIMEOUT_MS);

  // Merge timeout signal with caller's signal if provided
  const callerSignal = options.signal;
  const signal = callerSignal
    ? AbortSignal.any([timeoutController.signal, callerSignal])
    : timeoutController.signal;

  try {
    // Build headers respecting caller-provided values for content-type
    // JSON:API endpoints set Content-Type: application/vnd.api+json
    // Default to application/json only if caller doesn't specify
    const callerHeaders = (options.headers ?? {}) as Record<string, string>;
    const criticalHeaders: Record<string, string> = {
      Accept: callerHeaders["Accept"] ?? "application/json",
      ...(hasBody ? { "Content-Type": callerHeaders["Content-Type"] ?? "application/json" } : {}),
      "X-Requested-With": "XMLHttpRequest",
    };

    // Critical headers (security) override, but preserve caller's content-type if set
    const mergedHeaders: Record<string, string> = {
      ...criticalHeaders,
      ...callerHeaders,
    };

    const response = await fetch(url, {
      ...options,
      headers: mergedHeaders,
      credentials: "include",
      signal,
    });

    clearTimeout(timeoutId);

    // Check for non-JSON responses (e.g., HTML error pages from proxies/CDNs)
    const contentType = response.headers.get("content-type");
    const isJson =
      contentType?.includes("application/json") ||
      contentType?.includes("application/vnd.api+json");

    if (!response.ok) {
      // Parse JSON:API error format:
      // { errors: [{ title, detail, status, source: { pointer } }] }
      // Fallback to { message } for backward compatibility.
      // When a field-level source.pointer is present, prefix the detail with
      // the field name so users see e.g. "user_id is required" instead of a
      // bare "is required".
      const body = isJson ? await response.json().catch(() => ({})) : {};
      const firstError = body.errors?.[0];
      // Only prefix the field name when there is a genuine per-error detail to
      // prefix; otherwise the field name would be glued onto a generic fallback
      // (e.g. "user_id API error: 422").
      const perErrorDetail = firstError?.detail || firstError?.title;
      const detail = perErrorDetail || body.message || `API error: ${response.status}`;
      const fieldName = perErrorDetail ? extractFieldName(firstError?.source?.pointer) : undefined;
      const message = fieldName ? `${fieldName} ${detail}` : detail;
      throw new ApiError(message, response.status, body);
    }

    return response;
  } catch (error) {
    clearTimeout(timeoutId);

    // Handle request timeout vs user-initiated abort
    if (error instanceof Error && error.name === "AbortError") {
      // Check if the caller's signal triggered the abort
      if (callerSignal?.aborted) {
        throw error; // Re-throw the original abort error for caller handling
      }
      throw new ApiError("Request timed out. Please check your connection and try again.", 408, {});
    }

    throw error;
  }
}

// NOTE: Response types are manually maintained (not generated from OpenAPI spec).
// The backend's OpenAPI spec does not currently expose complete path schemas.
// Update these when the spec is improved or when backend contracts change.

/** User type returned by /api/me endpoint */
export interface User {
  id: string;
  email: string;
  confirmed_at: string | null;
  last_sign_in_at: string | null;
}

export const api = {
  auth: {
    me: () =>
      apiFetch<{
        data: User;
      }>("/me"),
    logout: () => apiFetch<{ end_session_url?: string }>("/auth/logout", { method: "POST" }),
    devLogin: () => apiFetch<{ data: User }>("/auth/dev-login", { method: "POST" }),
  },
  pods: {
    // JSON:API endpoints - explicitly set both Accept and Content-Type headers
    list: () =>
      apiFetch<{ data: JsonApiPod[] }>("/json/pods", {
        headers: { Accept: JSON_API_CONTENT_TYPE },
      }),
    get: (id: string) =>
      apiFetch<{ data: JsonApiPod }>(`/json/pods/${id}`, {
        headers: { Accept: JSON_API_CONTENT_TYPE },
      }),
    create: (attrs: CreatePodPayload) =>
      apiFetch<{ data: JsonApiPod }>("/json/pods", {
        method: "POST",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "pod", attributes: attrs } }),
      }),
    update: (id: string, attrs: UpdatePodPayload) =>
      apiFetch<{ data: JsonApiPod }>(`/json/pods/${id}`, {
        method: "PATCH",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "pod", id, attributes: attrs } }),
      }),
    delete: (id: string) =>
      apiFetchVoid(`/json/pods/${id}`, {
        method: "DELETE",
        headers: { Accept: JSON_API_CONTENT_TYPE },
      }),
    deploy: (id: string) =>
      apiFetch<{ data: JsonApiPod }>(`/json/pods/${id}/deploy`, {
        method: "PATCH",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "pod", id } }),
      }),
    stop: (id: string) =>
      apiFetch<{ data: JsonApiPod }>(`/json/pods/${id}/stop`, {
        method: "PATCH",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "pod", id } }),
      }),
    start: (id: string) =>
      apiFetch<{ data: JsonApiPod }>(`/json/pods/${id}/start`, {
        method: "PATCH",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "pod", id } }),
      }),
    destroyK8s: (id: string) =>
      apiFetch<{ data: JsonApiPod }>(`/json/pods/${id}/destroy-k8s`, {
        method: "PATCH",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "pod", id } }),
      }),
  },
  clusters: {
    list: () =>
      apiFetch<{ data: JsonApiCluster[] }>("/json/clusters", {
        headers: { Accept: JSON_API_CONTENT_TYPE },
      }),
  },
  domains: {
    // pod_id is exposed as a JSON:API attribute, so it is filtered via the
    // ?filter[pod_id]= query param.
    list: (podId?: string) =>
      apiFetch<{ data: JsonApiDomain[] }>(
        `/json/domains${podId ? `?filter[pod_id]=${encodeURIComponent(podId)}` : ""}`,
        {
          headers: { Accept: JSON_API_CONTENT_TYPE },
        }
      ),
    create: (payload: CreateDomainPayload) =>
      apiFetch<{ data: JsonApiDomain }>("/json/domains", {
        method: "POST",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "domain", attributes: payload } }),
      }),
    delete: (id: string) =>
      apiFetchVoid(`/json/domains/${id}`, {
        method: "DELETE",
        headers: { Accept: JSON_API_CONTENT_TYPE },
      }),
    // The verify action accepts no input — it resolves DNS in an after_action
    // hook and transitions status (pending → verified, or → error).
    verify: (id: string) =>
      apiFetch<{ data: JsonApiDomain }>(`/json/domains/${id}/verify`, {
        method: "PATCH",
        headers: {
          Accept: JSON_API_CONTENT_TYPE,
          "Content-Type": JSON_API_CONTENT_TYPE,
        },
        body: JSON.stringify({ data: { type: "domain", id } }),
      }),
  },
  catalog: {
    // GET-only. Includes are requested explicitly so the related Category and
    // AppVersions are present in the compound document regardless of backend
    // default-include behavior.
    apps: {
      list: () =>
        apiFetch<JsonApiResponse<JsonApiApp[]>>("/json/apps?include=category,app_versions", {
          headers: { Accept: JSON_API_CONTENT_TYPE },
        }),
      get: (id: string) =>
        apiFetch<JsonApiResponse<JsonApiApp>>(`/json/apps/${id}?include=category,app_versions`, {
          headers: { Accept: JSON_API_CONTENT_TYPE },
        }),
    },
    categories: {
      list: () =>
        apiFetch<{ data: JsonApiCategory[] }>("/json/categories", {
          headers: { Accept: JSON_API_CONTENT_TYPE },
        }),
    },
    appVersions: {
      list: () =>
        apiFetch<{ data: JsonApiAppVersion[] }>("/json/app-versions", {
          headers: { Accept: JSON_API_CONTENT_TYPE },
        }),
    },
  },
};
