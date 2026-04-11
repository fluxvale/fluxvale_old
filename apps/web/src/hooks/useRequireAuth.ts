import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { useMe, type User } from "../api/hooks";

interface UseRequireAuthReturn {
  user: User | null | undefined;
  isLoading: boolean;
}

/**
 * Hook that redirects to login if user is not authenticated.
 * Returns the user data when authenticated.
 * Treats "needs redirect" as loading to prevent flash of protected content.
 */
export function useRequireAuth(): UseRequireAuthReturn {
  const { data: user, isLoading } = useMe();
  const navigate = useNavigate();

  useEffect(() => {
    if (!isLoading && !user) {
      navigate("/login", { replace: true });
    }
  }, [user, isLoading, navigate]);

  // Return isLoading=true when we need to redirect to prevent flash
  const needsRedirect = !isLoading && !user;

  return { user, isLoading: isLoading || needsRedirect };
}
