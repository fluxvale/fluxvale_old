import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { useMe, type User } from "@/api/hooks";

interface UseRequireAuthReturn {
  user: User | null | undefined;
  isLoading: boolean;
  isAuthenticated: boolean;
  isRedirecting: boolean;
}

/**
 * Hook that redirects to login if user is not authenticated.
 * Returns explicit states for loading, authentication, and redirect.
 */
export function useRequireAuth(): UseRequireAuthReturn {
  const { data: user, isLoading } = useMe();
  const navigate = useNavigate();

  const isAuthenticated = !!user;
  const isRedirecting = !isLoading && !user;

  useEffect(() => {
    if (isRedirecting) {
      navigate("/login", { replace: true });
    }
  }, [isRedirecting, navigate]);

  return { user, isLoading, isAuthenticated, isRedirecting };
}
