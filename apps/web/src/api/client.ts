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

export async function apiFetch<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
  const url = `${API_BASE}${endpoint}`;

  const response = await fetch(url, {
    ...options,
    headers: {
      Accept: "application/vnd.api+json",
      "Content-Type": "application/vnd.api+json",
      "X-Requested-With": "XMLHttpRequest", // CSRF protection header
      ...options.headers,
    },
    credentials: "include", // Required for session cookie support
  });

  if (!response.ok) {
    const error = await response.json().catch(() => ({}));
    throw new ApiError(error.message || `API error: ${response.status}`, response.status, error);
  }

  // Handle 204 No Content (logout endpoint)
  if (response.status === 204) {
    return undefined as T;
  }

  return response.json();
}

// Auth API methods
export const api = {
  auth: {
    // /api/me returns flat object { id, email, confirmed_at, last_sign_in_at } - NOT JSON:API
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
      apiFetch("/auth/magic-link", { method: "POST", body: JSON.stringify({ email }) }),
    verifyMagicLink: (token: string) =>
      apiFetch("/auth/verify", { method: "POST", body: JSON.stringify({ token }) }),
    logout: () => apiFetch<void>("/auth/logout", { method: "POST" }),
  },
};
