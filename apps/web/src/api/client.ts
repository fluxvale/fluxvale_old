// Types will be imported from generated types file
// import type { paths } from "./types";

const API_BASE = "/api";

/**
 * Generic error class for API failures.
 */
export class ApiError extends Error {
  constructor(
    message: string,
    public status: number,
    public data: any
  ) {
    super(message);
    this.name = "ApiError";
  }
}

/**
 * Generic fetch wrapper for API calls.
 * Automatically includes credentials (cookies) for session auth.
 */
export async function apiFetch<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
  const url = `${API_BASE}${endpoint}`;

  const response = await fetch(url, {
    ...options,
    headers: {
      Accept: "application/vnd.api+json",
      "Content-Type": "application/vnd.api+json",
      ...options.headers,
    },
    credentials: "include", // Important: includes session cookies
  });

  if (!response.ok) {
    const error = await response.json().catch(() => ({}));
    throw new ApiError(error.message || `API error: ${response.status}`, response.status, error);
  }

  return response.json();
}
