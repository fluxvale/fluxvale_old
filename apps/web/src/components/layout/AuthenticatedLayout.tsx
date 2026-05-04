import { useNavigate } from "react-router-dom";
import { useRequireAuth } from "@/features/auth";
import { useLogout } from "@/api/hooks";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { Spinner } from "@/components/ui/Spinner";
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
  const navigate = useNavigate();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();
  const [logoutError, setLogoutError] = useState<string | null>(null);

  const handleLogout = () => {
    setLogoutError(null);
    logout(undefined, {
      onSuccess: () => navigate("/login"),
      onError: (err) => {
        setLogoutError(err instanceof Error ? err.message : "Logout failed. Please try again.");
      },
    });
  };

  // Handle auth errors with retry option
  if (isAuthError) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center p-4">
        <div className="text-center max-w-md">
          <div className="w-16 h-16 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <svg
              className="w-8 h-8 text-red-600"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={2}
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L4.082 16.5c-.77.833.192 2.5 1.732 2.5z"
              />
            </svg>
          </div>
          <h1 className="text-2xl font-bold text-gray-900 mb-2">Failed to load your session</h1>
          <p className="text-gray-600 mb-6">
            {authError?.message || "Please check your connection and try again."}
          </p>
          <div className="flex flex-col sm:flex-row gap-3 justify-center">
            <button
              onClick={() => window.location.reload()}
              className="inline-flex items-center justify-center px-6 py-3 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
            >
              Refresh Page
            </button>
            {onAuthError && (
              <button
                onClick={onAuthError}
                className="inline-flex items-center justify-center px-6 py-3 bg-gray-200 hover:bg-gray-300 text-gray-700 font-medium rounded-lg transition-colors"
              >
                Go Back
              </button>
            )}
          </div>
        </div>
      </div>
    );
  }

  // Loading state - show spinner with header
  if (isBlocked || !user) {
    return (
      <div className="min-h-screen bg-gray-50">
        <DashboardHeader
          user={{ id: "", email: "", confirmed_at: null, last_sign_in_at: null }}
          isLoggingOut={isLoggingOut}
          onLogout={handleLogout}
        />
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="flex items-center justify-center py-12">
            <Spinner size="lg" />
          </div>
        </main>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-gray-50">
      <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
      {logoutError && (
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-4">
          <div className="p-4 bg-red-50 border border-red-200 rounded-lg">
            <p className="text-red-700">{logoutError}</p>
          </div>
        </div>
      )}
      {children}
    </div>
  );
}

export type { AuthenticatedLayoutProps };
