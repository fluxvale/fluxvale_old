import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { api, ApiError, type User } from "./client";

// Query keys for cache management
export const queryKeys = {
  auth: {
    me: ["auth", "me"] as const,
  },
};

// Re-export User type for convenience
export type { User };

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
    staleTime: 30 * 1000, // 30 seconds - detect session expiry quickly
    refetchOnWindowFocus: true, // Re-check auth when user returns to tab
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
      // Remove auth data from cache, preserving other data
      queryClient.removeQueries({ queryKey: queryKeys.auth.me });
    },
  });
}
