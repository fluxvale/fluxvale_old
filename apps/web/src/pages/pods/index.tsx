import { Link } from "react-router-dom";
import { useRequireAuth } from "@/features/auth";
import { usePods } from "@/api/hooks";
import { PodCard, PodActionsProvider } from "@/features/pods";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { Spinner } from "@/components/ui/Spinner";

export function PodListPage() {
  const { user } = useRequireAuth();

  // Poll when any pods are in transitional states - usePods handles this internally
  const {
    data: pods,
    isLoading,
    error,
    refetch,
  } = usePods({
    shouldPoll: true, // Enable polling - hook checks internally for transitional pods
  });

  // Show polling indicator when any pods are in transitional states
  const hasTransitionalPods =
    pods?.some((p) => ["pending", "deploying"].includes(p.status)) ?? false;

  // Loading state within authenticated layout
  if (isLoading) {
    return (
      <AuthenticatedLayout>
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="flex items-center justify-center py-12">
            <Spinner size="lg" />
          </div>
        </main>
      </AuthenticatedLayout>
    );
  }

  // Error state - still within layout
  if (error) {
    return (
      <AuthenticatedLayout>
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
      </AuthenticatedLayout>
    );
  }

  if (!user) return null;

  const isEmpty = !pods || pods.length === 0;

  return (
    <PodActionsProvider>
      <AuthenticatedLayout>
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          {/* Header */}
          <div className="flex items-center justify-between mb-8">
            <div>
              <h1 className="text-2xl font-bold text-gray-900">Your Pods</h1>
              <p className="text-gray-600 mt-1">Manage your containerized applications</p>
              {hasTransitionalPods && (
                <span className="text-sm text-indigo-600 mt-1 block">
                  Polling for status updates...
                </span>
              )}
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
      </AuthenticatedLayout>
    </PodActionsProvider>
  );
}
