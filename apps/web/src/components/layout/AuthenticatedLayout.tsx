import { useRequireAuth } from "@/features/auth";
import { useLogout } from "@/api/hooks";
import { AppShell } from "@/components/layout/AppShell";
import { Spinner } from "@/components/ui/Spinner";
import { Alert } from "@/components/ui/Alert";
import { Button } from "@/components/ui/Button";
import { AlertTriangle } from "lucide-react";
import type { ReactNode } from "react";
import { useState } from "react";

interface AuthenticatedLayoutProps {
  children: ReactNode;
  onAuthError?: () => void;
}

/**
 * Shared layout that gates on authentication, then renders the authenticated
 * app shell (sidebar + content). Handles auth-error, loading, and logout-error
 * states so individual pages don't duplicate that logic.
 */
export function AuthenticatedLayout({ children, onAuthError }: AuthenticatedLayoutProps) {
  const { user, isBlocked, isError: isAuthError, error: authError } = useRequireAuth();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();
  const [logoutError, setLogoutError] = useState<string | null>(null);

  const handleLogout = () => {
    setLogoutError(null);
    logout(undefined, {
      onError: (err) => {
        setLogoutError(err instanceof Error ? err.message : "Logout failed. Please try again.");
      },
    });
  };

  // Handle auth errors with retry option
  if (isAuthError) {
    return (
      <div className="bg-surface-sunken flex min-h-screen items-center justify-center p-4">
        <div className="max-w-md text-center">
          <div className="mx-auto mb-4 flex h-16 w-16 items-center justify-center rounded-full bg-danger-muted">
            <AlertTriangle className="h-8 w-8 text-danger" aria-hidden="true" />
          </div>
          <h1 className="mb-2 text-2xl font-bold text-content">Failed to load your session</h1>
          <p className="mb-6 text-content-muted">
            {authError?.message || "Please check your connection and try again."}
          </p>
          <div className="flex flex-col justify-center gap-3 sm:flex-row">
            <Button onClick={() => window.location.reload()}>Refresh Page</Button>
            {onAuthError && (
              <Button variant="secondary" onClick={onAuthError}>
                Go Back
              </Button>
            )}
          </div>
        </div>
      </div>
    );
  }

  // Loading state (no user yet, not an error)
  if (isBlocked || !user) {
    return (
      <div className="bg-surface-sunken flex min-h-screen items-center justify-center">
        <Spinner size="lg" />
      </div>
    );
  }

  return (
    <AppShell user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout}>
      {logoutError && (
        <div className="mx-auto max-w-7xl px-4 pt-4 sm:px-6 lg:px-8">
          <Alert variant="danger">{logoutError}</Alert>
        </div>
      )}
      {children}
    </AppShell>
  );
}

export type { AuthenticatedLayoutProps };
