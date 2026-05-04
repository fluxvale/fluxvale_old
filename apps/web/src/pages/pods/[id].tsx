import { useParams, Link, useNavigate } from "react-router-dom";
import { useRequireAuth } from "@/features/auth";
import { useLogout, usePod, useClusters } from "@/api/hooks";
import { PodStatusBadge, PodActions, usePollPodStatus, PodActionsProvider } from "@/features/pods";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { Spinner } from "@/components/ui/Spinner";
import type { PodStatus } from "@/api/pod-types";
import { useState } from "react";
import { cn } from "@/lib/utils";

// Component to display env var values with mask/show toggle
function EnvVarValue({ value }: { value: string }) {
  const [show, setShow] = useState(false);

  const toggleShow = () => setShow(!show);

  return (
    <div className="flex items-center gap-2 flex-1 min-w-0">
      <span
        className={cn(
          "text-sm font-mono truncate",
          show ? "text-gray-900" : "text-gray-400 italic"
        )}
        title={show ? value : "Click to reveal"}
      >
        {show ? value : "••••••••"}
      </span>
      <button
        type="button"
        onClick={toggleShow}
        className="text-gray-400 hover:text-gray-600 p-1 rounded transition-colors flex-shrink-0"
        aria-label={show ? "Hide value" : "Show value"}
        title={show ? "Hide value" : "Show value"}
      >
        {show ? (
          <svg className="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={2}
              d="M13.875 18.825A10.05 10.05 0 0112 19c-4.478 0-8.268-2.943-9.543-7a9.97 9.97 0 011.563-3.029m5.858.908a3 3 0 114.243 4.243M9.878 9.878l4.242 4.242M9.88 9.88l-3.29-3.29m7.532 7.532l3.29 3.29M3 3l3.59 3.59m0 0A9.953 9.953 0 0112 5c4.478 0 8.268 2.943 9.543 7a10.025 10.025 0 01-4.132 5.411m0 0L21 21"
            />
          </svg>
        ) : (
          <svg className="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={2}
              d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
            />
            <path
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={2}
              d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
            />
          </svg>
        )}
      </button>
    </div>
  );
}

const TRANSITIONAL_STATUSES: PodStatus[] = ["deploying", "pending"];

export function PodDetailPage() {
  const { user, isBlocked, isError: isAuthError, error: authError } = useRequireAuth();
  const navigate = useNavigate();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();
  const { id } = useParams<{ id: string }>();

  // Track the target status based on the last lifecycle action
  const [pollTarget, setPollTarget] = useState<PodStatus>("running");

  const handleLogout = () => {
    logout(undefined, {
      onSuccess: () => navigate("/login"),
    });
  };

  // Hooks must be called before any conditional returns
  const { data: pod, isLoading: podLoading, error: podError, refetch } = usePod(id || "");
  const { data: clusters, error: clustersError } = useClusters();

  // Poll for status changes during transitional states
  const shouldPoll = pod && TRANSITIONAL_STATUSES.includes(pod.status);
  usePollPodStatus(shouldPoll ? id || "" : "", pollTarget);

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

  // Handle lifecycle actions with appropriate polling targets
  const handleAction = (action: "deploy" | "start" | "stop" | "destroyK8s" | "delete") => {
    // Set the appropriate target status for polling
    if (action === "stop") {
      setPollTarget("stopped");
    } else if (action === "delete" || action === "destroyK8s") {
      // Navigate away after delete/destroy since pod no longer exists
      navigate("/pods");
      return;
    } else {
      setPollTarget("running");
    }
    refetch();
  };

  if (isBlocked || !user || podLoading) {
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

  if (podError || !pod) {
    return (
      <div className="min-h-screen bg-gray-50">
        <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="bg-red-50 border border-red-200 rounded-lg p-6 text-center">
            <h2 className="text-lg font-semibold text-red-800 mb-2">Pod not found</h2>
            <p className="text-red-600 mb-4">
              The pod you're looking for doesn't exist or you don't have access to it.
            </p>
            <Link
              to="/pods"
              className="px-4 py-2 bg-indigo-600 text-white rounded-md hover:bg-indigo-700 transition-colors"
            >
              Back to Pods
            </Link>
          </div>
        </main>
      </div>
    );
  }

  const cluster = clusters?.find((c) => c.id === pod.clusterId);

  return (
    <PodActionsProvider>
      <div className="min-h-screen bg-gray-50">
        <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          {/* Breadcrumb */}
          <div className="mb-6">
            <Link
              to="/pods"
              className="text-sm text-gray-600 hover:text-indigo-600 transition-colors"
            >
              ← Back to Pods
            </Link>
          </div>

          {/* Header */}
          <div className="flex items-start justify-between mb-8">
            <div>
              <h1 className="text-2xl font-bold text-gray-900">{pod.name}</h1>
              <div className="flex items-center gap-3 mt-2">
                <PodStatusBadge status={pod.status} />
                {shouldPoll && (
                  <span className="text-sm text-indigo-600">Polling for status updates...</span>
                )}
              </div>
            </div>
            <div className="flex items-center gap-2">
              <PodActions
                pod={pod}
                onAction={(action) => {
                  handleAction(action);
                }}
              />
            </div>
          </div>

          {/* Status message */}
          {pod.status_message && (
            <div className="mb-6 p-4 bg-indigo-50 border border-indigo-200 rounded-lg">
              <p className="text-sm text-indigo-800">{pod.status_message}</p>
            </div>
          )}

          {/* Details Grid */}
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            {/* Main Info */}
            <div className="lg:col-span-2 space-y-6">
              <div className="bg-white rounded-lg border border-gray-200 p-6">
                <h2 className="text-lg font-semibold text-gray-900 mb-4">Configuration</h2>
                <dl className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  <div>
                    <dt className="text-sm font-medium text-gray-500">Image</dt>
                    <dd className="mt-1 text-sm text-gray-900">{pod.image}</dd>
                  </div>
                  <div>
                    <dt className="text-sm font-medium text-gray-500">Port</dt>
                    <dd className="mt-1 text-sm text-gray-900">{pod.port}</dd>
                  </div>
                  <div>
                    <dt className="text-sm font-medium text-gray-500">Subdomain</dt>
                    <dd className="mt-1 text-sm text-gray-900">
                      {pod.subdomain ? `${pod.subdomain}.fluxvale.dev` : "Not set"}
                    </dd>
                  </div>
                  <div>
                    <dt className="text-sm font-medium text-gray-500">Slug</dt>
                    <dd className="mt-1 text-sm text-gray-900">{pod.slug}</dd>
                  </div>
                  {pod.namespace && (
                    <div>
                      <dt className="text-sm font-medium text-gray-500">Namespace</dt>
                      <dd className="mt-1 text-sm text-gray-900">{pod.namespace}</dd>
                    </div>
                  )}
                </dl>
              </div>

              {/* Environment Variables */}
              {Object.keys(pod.env_vars).length > 0 && (
                <div className="bg-white rounded-lg border border-gray-200 p-6">
                  <h2 className="text-lg font-semibold text-gray-900 mb-4">
                    Environment Variables
                  </h2>
                  <div className="space-y-2">
                    {Object.entries(pod.env_vars).map(([key, value]) => (
                      <div
                        key={key}
                        className="flex items-center gap-4 py-2 border-b border-gray-100 last:border-0"
                      >
                        <code className="text-sm font-mono text-indigo-700 bg-indigo-50 px-2 py-1 rounded flex-shrink-0">
                          {key}
                        </code>
                        <EnvVarValue value={value} />
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </div>

            {/* Sidebar */}
            <div className="space-y-6">
              {/* Resources */}
              <div className="bg-white rounded-lg border border-gray-200 p-6">
                <h2 className="text-lg font-semibold text-gray-900 mb-4">Resources</h2>
                <dl className="space-y-3">
                  <div className="flex justify-between">
                    <dt className="text-sm text-gray-500">CPU</dt>
                    <dd className="text-sm font-medium text-gray-900">{pod.cpu_cores} cores</dd>
                  </div>
                  <div className="flex justify-between">
                    <dt className="text-sm text-gray-500">Memory</dt>
                    <dd className="text-sm font-medium text-gray-900">{pod.memory_mb} MB</dd>
                  </div>
                  <div className="flex justify-between">
                    <dt className="text-sm text-gray-500">Storage</dt>
                    <dd className="text-sm font-medium text-gray-900">
                      {pod.storage_gb > 0 ? `${pod.storage_gb} GB` : "None"}
                    </dd>
                  </div>
                </dl>
              </div>

              {/* Cluster */}
              {cluster && (
                <div className="bg-white rounded-lg border border-gray-200 p-6">
                  <h2 className="text-lg font-semibold text-gray-900 mb-4">Cluster</h2>
                  <p className="text-sm font-medium text-gray-900">{cluster.name}</p>
                  <p className="text-sm text-gray-500">{cluster.region}</p>
                </div>
              )}
              {clustersError && (
                <div className="bg-amber-50 rounded-lg border border-amber-200 p-4">
                  <p className="text-sm text-amber-800">Failed to load cluster details</p>
                </div>
              )}

              {/* Timestamps */}
              <div className="bg-white rounded-lg border border-gray-200 p-6">
                <h2 className="text-lg font-semibold text-gray-900 mb-4">Timeline</h2>
                <dl className="space-y-3 text-sm">
                  <div>
                    <dt className="text-gray-500">Created</dt>
                    <dd className="font-medium text-gray-900">
                      {new Date(pod.inserted_at).toLocaleString()}
                    </dd>
                  </div>
                  <div>
                    <dt className="text-gray-500">Last Updated</dt>
                    <dd className="font-medium text-gray-900">
                      {new Date(pod.updated_at).toLocaleString()}
                    </dd>
                  </div>
                </dl>
              </div>
            </div>
          </div>
        </main>
      </div>
    </PodActionsProvider>
  );
}
