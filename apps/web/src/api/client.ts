const API_BASE = "/api";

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

  const response = await fetch(url, {
    ...options,
    headers: {
      Accept: "application/json",
      ...(hasBody ? { "Content-Type": "application/json" } : {}),
      "X-Requested-With": "XMLHttpRequest",
      ...options.headers,
    },
    credentials: "include",
  });

  if (!response.ok) {
    const error = await response.json().catch(() => ({}));
    throw new ApiError(error.message || `API error: ${response.status}`, response.status, error);
  }

  if (response.status === 204) {
    return undefined;
  }

  return response.json();
}

// NOTE: Response types are manually maintained (not generated from OpenAPI spec).
// The backend's OpenAPI spec does not currently expose complete path schemas.
// Update these when the spec is improved or when backend contracts change.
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
        data: {
          id: string;
          email: string;
          confirmed_at: string | null;
          last_sign_in_at: string | null;
        };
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
