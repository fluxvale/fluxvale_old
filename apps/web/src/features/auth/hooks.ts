import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { useMe, type User } from "@/api/hooks";

interface UseRequireAuthReturn {
  user: User | null | undefined;
  isBlocked: boolean;
  isAuthenticated: boolean;
  isError: boolean;
  error: Error | null;
}

/**
 * Hook that redirects to login if user is not authenticated.
 * Returns a single `isBlocked` state to prevent UI flicker between
 * loading and redirecting states.
 *
 * Only redirects when the query has settled successfully with null
 * (not authenticated). Does NOT redirect on errors to avoid logging
 * out users on transient network issues.
 */
export function useRequireAuth(): UseRequireAuthReturn {
  const { data: user, isLoading, isError, error } = useMe();
  const navigate = useNavigate();

  const isAuthenticated = !!user;

  // Only redirect when query has settled successfully with null (not authenticated)
  // Don't redirect on errors - let the caller handle error state
  const needsRedirect = !isLoading && !isError && user === null;

  // isBlocked covers both loading phase and the brief moment before navigation
  // This prevents the one-frame flicker that would occur with separate isLoading/isRedirecting
  const isBlocked = isLoading || needsRedirect;

  useEffect(() => {
    if (needsRedirect) {
      navigate("/login", { replace: true });
    }
  }, [needsRedirect, navigate]);

  return { user, isBlocked, isAuthenticated, isError, error };
}
