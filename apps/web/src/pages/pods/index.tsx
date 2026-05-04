import { Link, useNavigate } from "react-router-dom";
import { useRequireAuth } from "@/features/auth";
import { usePods, useLogout } from "@/api/hooks";
import { PodCard } from "@/features/pods";
import { PodActionsProvider } from "@/features/pods/PodActionsContext";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { Spinner } from "@/components/ui/Spinner";

export function PodListPage() {
  const { user, isBlocked, isError: isAuthError, error: authError } = useRequireAuth();
  const navigate = useNavigate();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();
  const { data: pods, isLoading, error, refetch } = usePods();

  const handleLogout = () => {
    logout(undefined, {
      onSuccess: () => navigate("/login"),
    });
  };

  // Handle auth errors with retry option (consistent with dashboard)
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

  if (isBlocked || !user || isLoading) {
    return (
      <div className="min-h-screen bg-gray-50">
        <DashboardHeader
          user={user ?? { id: "", email: "", confirmed_at: null, last_sign_in_at: null }}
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

  if (error) {
    return (
      <div className="min-h-screen bg-gray-50">
        <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="bg-red-50 border border-red-200 rounded-lg p-6 text-center">
            <h2 className="text-lg font-semibold text-red-800 mb-2">Failed to load pods</h2>
            <p className="text-red-600 mb-4">
              There was an error loading your pods. Please try again.
            </p>
            <button
              onClick={() => refetch()}
              className="px-4 py-2 bg-red-600 text-white rounded-md hover:bg-red-700 transition-colors"
            >
              Retry
            </button>
          </div>
        </main>
      </div>
    );
  }

  const isEmpty = !pods || pods.length === 0;

  return (
    <PodActionsProvider>
      <div className="min-h-screen bg-gray-50">
        <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          {/* Header */}
          <div className="flex items-center justify-between mb-8">
            <div>
              <h1 className="text-2xl font-bold text-gray-900">Your Pods</h1>
              <p className="text-gray-600 mt-1">Manage your containerized applications</p>
            </div>
            <Link
              to="/pods/new"
              className="px-4 py-2 bg-indigo-600 text-white font-medium rounded-md hover:bg-indigo-700 transition-colors"
            >
              Create Pod
            </Link>
          </div>

          {/* Content */}
          {isEmpty ? (
            <div className="bg-white rounded-lg border border-gray-200 p-12 text-center">
              <div className="max-w-md mx-auto">
                <h2 className="text-xl font-semibold text-gray-900 mb-2">No pods yet</h2>
                <p className="text-gray-600 mb-6">
                  Deploy your first containerized application to get started.
                </p>
                <Link
                  to="/pods/new"
                  className="inline-flex items-center px-6 py-3 bg-indigo-600 text-white font-medium rounded-md hover:bg-indigo-700 transition-colors"
                >
                  Deploy Your First App
                </Link>
              </div>
            </div>
          ) : (
            <div className="grid gap-4">
              {pods.map((pod) => (
                <PodCard key={pod.id} pod={pod} />
              ))}
            </div>
          )}
        </main>
      </div>
    </PodActionsProvider>
  );
}
