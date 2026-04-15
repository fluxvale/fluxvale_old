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

export async function apiFetch<T>(
  endpoint: string,
  options: RequestInit = {}
): Promise<T | undefined> {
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
    const response = await fetch(url, {
      ...options,
      headers: {
        Accept: "application/json",
        ...(hasBody ? { "Content-Type": "application/json" } : {}),
        "X-Requested-With": "XMLHttpRequest",
        ...options.headers,
      },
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

    if (response.status === 204) {
      return undefined;
    }

    if (!isJson) {
      throw new ApiError(
        `Unexpected response format: expected JSON, got ${contentType || "unknown"}`,
        response.status,
        {}
      );
    }

    return response.json();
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
 */
function mergeAbortSignals(signal1: AbortSignal, signal2: AbortSignal): AbortSignal {
  const controller = new AbortController();

  const onAbort = () => controller.abort();
  signal1.addEventListener("abort", onAbort);
  signal2.addEventListener("abort", onAbort);

  // Clean up listeners when either signal aborts
  const cleanup = () => {
    signal1.removeEventListener("abort", onAbort);
    signal2.removeEventListener("abort", onAbort);
  };
  signal1.addEventListener("abort", cleanup);
  signal2.addEventListener("abort", cleanup);

  return controller.signal;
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
    logout: () => apiFetch<void>("/auth/logout", { method: "POST" }),
  },
};
