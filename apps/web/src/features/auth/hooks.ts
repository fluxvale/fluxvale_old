import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { useMe, type User } from "@/api/hooks";

interface UseRequireAuthReturn {
  user: User | null | undefined;
  isBlocked: boolean;
  isAuthenticated: boolean;
}

/**
 * Hook that redirects to login if user is not authenticated.
 * Returns a single `isBlocked` state to prevent UI flicker between
 * loading and redirecting states.
 */
export function useRequireAuth(): UseRequireAuthReturn {
  const { data: user, isLoading } = useMe();
  const navigate = useNavigate();

  const isAuthenticated = !!user;

  // Compute redirect condition synchronously
  const needsRedirect = !isLoading && !user;

  // isBlocked covers both loading phase and the brief moment before navigation
  // This prevents the one-frame flicker that would occur with separate isLoading/isRedirecting
  const isBlocked = isLoading || needsRedirect;

  useEffect(() => {
    if (needsRedirect) {
      navigate("/login", { replace: true });
    }
  }, [needsRedirect, navigate]);

  return { user, isBlocked, isAuthenticated };
}
