const API_BASE = "/api";
const REQUEST_TIMEOUT_MS = 30000; // 30 seconds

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
  const isJson = contentType?.includes("application/json");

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
 */
export async function apiFetchVoid(endpoint: string, options: RequestInit = {}): Promise<void> {
  await executeRequest(endpoint, options);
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
    ? mergeAbortSignals(timeoutController.signal, callerSignal)
    : timeoutController.signal;

  try {
    // Protect critical headers from being overridden by caller
    // Caller headers are merged AFTER critical headers to ensure they can't override
    const callerHeaders = options.headers ?? {};
    const criticalHeaders: Record<string, string> = {
      Accept: "application/json",
      ...(hasBody ? { "Content-Type": "application/json" } : {}),
      "X-Requested-With": "XMLHttpRequest",
    };

    // Explicitly merge: critical headers take precedence over caller headers
    const mergedHeaders: Record<string, string> = {
      ...(callerHeaders as Record<string, string>),
      ...criticalHeaders, // These overwrite any caller-provided values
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
    const isJson = contentType?.includes("application/json");

    if (!response.ok) {
      // Parse JSON:API error format: { errors: [{ title, detail, status, code }] }
      // Fallback to { message } for backward compatibility
      const body = isJson ? await response.json().catch(() => ({})) : {};
      const detail =
        body.errors?.[0]?.detail ||
        body.errors?.[0]?.title ||
        body.message ||
        `API error: ${response.status}`;
      throw new ApiError(detail, response.status, body);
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

/**
 * Merge two AbortSignals into one that aborts when either aborts.
 * Uses native AbortSignal.any() for automatic cleanup (available in Node 20+ and modern browsers).
 */
function mergeAbortSignals(signal1: AbortSignal, signal2: AbortSignal): AbortSignal {
  // AbortSignal.any() is the native, memory-safe way to merge signals
  // It handles cleanup automatically when signals abort
  return AbortSignal.any([signal1, signal2]);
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

export interface MagicLinkResponse {
  status: string;
  message: string;
}

export interface VerifyResponse {
  user: {
    id: string;
    email: string;
  };
}

export const api = {
  auth: {
    me: () =>
      apiFetch<{
        data: User;
      }>("/me"),
    requestMagicLink: (email: string) =>
      apiFetch<MagicLinkResponse>("/auth/magic-link", {
        method: "POST",
        body: JSON.stringify({ email }),
      }),
    verifyMagicLink: (token: string) =>
      apiFetch<VerifyResponse>("/auth/verify", {
        method: "POST",
        body: JSON.stringify({ token }),
      }),
    logout: () => apiFetchVoid("/auth/logout", { method: "POST" }),
  },
};
