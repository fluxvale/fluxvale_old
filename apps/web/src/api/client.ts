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
      ...options.headers,
    },
    credentials: "include", // Required for session cookie support
  });

  if (!response.ok) {
    const error = await response.json().catch(() => ({}));
    throw new ApiError(error.message || `API error: ${response.status}`, response.status, error);
  }

  return response.json();
}

// User resource type from /api/me response
interface UserResource {
  id: string;
  attributes: {
    email: string;
    confirmed_at: string | null;
    last_sign_in_at: string | null;
  };
}

// Auth API methods
export const api = {
  auth: {
    me: () => apiFetch<{ data: UserResource }>("/me"),
    requestMagicLink: (email: string) =>
      apiFetch("/auth/magic-link", { method: "POST", body: JSON.stringify({ email }) }),
    verifyMagicLink: (token: string) =>
      apiFetch("/auth/verify", { method: "POST", body: JSON.stringify({ token }) }),
    logout: () => apiFetch("/auth/logout", { method: "POST" }),
  },
};
