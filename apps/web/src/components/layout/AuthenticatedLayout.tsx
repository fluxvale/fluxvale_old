import { useRequireAuth } from "@/features/auth";
import { useLogout } from "@/api/hooks";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { Spinner } from "@/components/ui/Spinner";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";
import type { ReactNode } from "react";
import { useState } from "react";

interface AuthenticatedLayoutProps {
  children: ReactNode;
  onAuthError?: () => void;
}

/**
 * Shared layout component that handles authentication state,
 * loading states, error states, and logout functionality.
 * Eliminates duplicate auth/loading/logout code across pages.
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
      <div className="min-h-screen bg-surface-sunken flex items-center justify-center p-4">
        <div className="text-center max-w-md">
          <div className="w-16 h-16 bg-danger-muted rounded-full flex items-center justify-center mx-auto mb-4">
            <Icon name="warning-triangle" className="w-8 h-8 text-danger" aria-hidden="true" />
          </div>
          <h1 className="text-2xl font-bold text-content mb-2">Failed to load your session</h1>
          <p className="text-content-muted mb-6">
            {authError?.message || "Please check your connection and try again."}
          </p>
          <div className="flex flex-col sm:flex-row gap-3 justify-center">
            <button
              onClick={() => window.location.reload()}
              className="inline-flex items-center justify-center px-6 py-3 bg-primary hover:bg-primary-hover text-on-primary font-medium rounded-lg transition-colors"
            >
              Refresh Page
            </button>
            {onAuthError && (
              <button
                onClick={onAuthError}
                className="inline-flex items-center justify-center px-6 py-3 bg-surface-strong hover:bg-surface-strong text-content-muted font-medium rounded-lg transition-colors"
              >
                Go Back
              </button>
            )}
          </div>
        </div>
      </div>
    );
  }

  // Loading state - show spinner with header (user is null during loading)
  if (isBlocked || !user) {
    return (
      <div className="min-h-screen bg-surface-sunken">
        <DashboardHeader user={null} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="flex items-center justify-center py-12">
            <Spinner size="lg" />
          </div>
        </main>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-surface-sunken">
      <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
      {logoutError && (
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-4">
          <div className="p-4 bg-danger-muted border border-border-danger rounded-lg">
            <p className="text-danger">{logoutError}</p>
          </div>
        </div>
      )}
      {children}
    </div>
  );
}

export type { AuthenticatedLayoutProps };
