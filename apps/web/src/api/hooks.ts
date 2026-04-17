import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { api, ApiError, type User } from "./client";

export const queryKeys = {
  auth: {
    me: ["auth", "me"] as const,
  },
};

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

export function useRequestMagicLink() {
  return useMutation({
    mutationFn: (email: string) => api.auth.requestMagicLink(email),
  });
}

/**
 * Hook to verify a magic link token.
 * Note: VerifyHandler component calls API directly instead of using this hook
 * to avoid React Query v5 state synchronization issues that caused stuck UI.
 */
export function useVerifyMagicLink() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: (token: string) => api.auth.verifyMagicLink(token),
    onSuccess: (data) => {
      // Pre-populate cache to prevent race condition where dashboard sees stale null
      queryClient.setQueryData(queryKeys.auth.me, data.user);
    },
  });
}

export function useLogout() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: () => api.auth.logout(),
    onSuccess: () => {
      queryClient.removeQueries({ queryKey: queryKeys.auth.me });
    },
  });
}
