import { useState } from "react";
import { useNavigate } from "react-router-dom";
import { useLogout } from "@/api/hooks";
import { useRequireAuth } from "@/features/auth";
import { Spinner } from "@/components/ui/Spinner";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { StatsGrid } from "@/features/dashboard/StatsGrid";
import { GettingStartedCard } from "@/features/dashboard/GettingStartedCard";

export function DashboardPage() {
  const { user, isBlocked, isError, error } = useRequireAuth();
  const navigate = useNavigate();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();
  const [logoutError, setLogoutError] = useState<string | null>(null);

  if (isBlocked) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <Spinner />
      </div>
    );
  }

  // Handle network/auth errors - show error panel with retry option
  if (isError) {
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
            {error?.message || "Please check your connection and try again."}
          </p>
          <button
            onClick={() => window.location.reload()}
            className="inline-flex items-center justify-center px-6 py-3 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
          >
            Refresh Page
          </button>
        </div>
      </div>
    );
  }

  if (!user) return null;

  const handleLogout = () => {
    setLogoutError(null);
    logout(undefined, {
      onSuccess: () => navigate("/login"),
      onError: (err) => {
        setLogoutError(err instanceof Error ? err.message : "Logout failed. Please try again.");
      },
    });
  };

  return (
    <div className="min-h-screen bg-gray-50">
      <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />

      <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {logoutError && (
          <div className="mb-6 p-4 bg-red-50 border border-red-200 rounded-lg">
            <p className="text-red-700">{logoutError}</p>
          </div>
        )}
        <div className="mb-8">
          <h1 className="text-3xl font-bold text-gray-900 tracking-tight">Welcome back!</h1>
          <p className="text-gray-700 mt-2 text-lg">
            Here&apos;s what&apos;s happening with your applications.
          </p>
        </div>

        <StatsGrid />
        <GettingStartedCard email={user.email} />
      </main>
    </div>
  );
}
