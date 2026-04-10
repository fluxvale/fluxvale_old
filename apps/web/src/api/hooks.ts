import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { api, ApiError } from "./client";

// Query keys for cache management
export const queryKeys = {
  auth: {
    me: ["auth", "me"] as const,
  },
};

// User type from /api/me response - backend returns flat structure, not JSON:API
export interface User {
  id: string;
  email: string;
  confirmed_at: string | null;
  last_sign_in_at: string | null;
}

/**
 * Hook to fetch current user session.
 * Returns `null` if not authenticated (401).
 */
export function useMe() {
  return useQuery({
    queryKey: queryKeys.auth.me,
    queryFn: async (): Promise<User | null> => {
      try {
        const response = await api.auth.me();
        // Backend returns { data: { id, email, confirmed_at, last_sign_in_at } }
        // Note: This is NOT JSON:API format - it's a flat object
        return response.data ?? null;
      } catch (error: unknown) {
        // Handle 401 as "not authenticated" - return null instead of throwing
        if (error instanceof ApiError && error.status === 401) {
          return null;
        }
        throw error;
      }
    },
    retry: false, // Don't retry on auth failures
    staleTime: 5 * 60 * 1000, // 5 minutes
  });
}

/**
 * Hook to request a magic link.
 * Backend expects: { "email": "user@example.com" }
 */
export function useRequestMagicLink() {
  return useMutation({
    mutationFn: (email: string) => api.auth.requestMagicLink(email),
  });
}

/**
 * Hook to verify a magic link token.
 * Backend expects: { "token": "TOKEN_VALUE" }
 */
export function useVerifyMagicLink() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: (token: string) => api.auth.verifyMagicLink(token),
    onSuccess: () => {
      // Invalidate and refetch user session
      queryClient.invalidateQueries({ queryKey: queryKeys.auth.me });
    },
  });
}

/**
 * Hook to logout.
 */
export function useLogout() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: () => api.auth.logout(),
    onSuccess: () => {
      // Clear all cached data on logout
      queryClient.clear();
    },
  });
}
