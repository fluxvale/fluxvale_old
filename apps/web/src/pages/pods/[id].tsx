import { useParams, Link, useNavigate } from "react-router-dom";
import { useQueryClient } from "@tanstack/react-query";
import { useRequireAuth } from "@/features/auth";
import { usePod, useClusters, queryKeys } from "@/api/hooks";
import { PodStatusBadge, PodActions, PodActionsProvider, type ActionType } from "@/features/pods";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { Spinner } from "@/components/ui/Spinner";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";
import type { PodStatus } from "@/api/pod-types";
import { useState, useCallback } from "react";
import { cn } from "@/lib/utils";
import { config } from "@/config";

// Sub-component to display cluster info
function ClusterInfo({
  clusters,
  clusterId,
}: {
  clusters: { id: string; name: string; region: string }[] | undefined;
  clusterId: string;
}) {
  const cluster = clusters?.find((c) => c.id === clusterId);
  if (!cluster) return null;

  return (
    <div className="bg-surface rounded-lg border border-border p-6">
      <h2 className="text-lg font-semibold text-content mb-4">Cluster</h2>
      <p className="text-sm font-medium text-content">{cluster.name}</p>
      <p className="text-sm text-content-muted">{cluster.region}</p>
    </div>
  );
}

// Component to display env var values with mask/show toggle
function EnvVarValue({ value }: { value: string }) {
  const [show, setShow] = useState(false);

  const toggleShow = () => setShow(!show);

  return (
    <div className="flex items-center gap-2 flex-1 min-w-0">
      <span
        className={cn(
          "text-sm font-mono truncate",
          show ? "text-content" : "text-content-subtle italic"
        )}
        title={show ? value : "Click to reveal"}
      >
        {show ? value : "••••••••"}
      </span>
      <button
        type="button"
        onClick={toggleShow}
        className="text-content-subtle hover:text-content-muted p-1 rounded transition-colors flex-shrink-0"
        aria-label={show ? "Hide value" : "Show value"}
        title={show ? "Hide value" : "Show value"}
      >
        <Icon name={show ? "eye-off" : "eye-on"} className="w-4 h-4" aria-hidden="true" />
      </button>
    </div>
  );
}

const TRANSITIONAL_STATUSES: PodStatus[] = ["deploying", "pending"];

export function PodDetailPage() {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  useRequireAuth();
  const { id } = useParams<{ id: string }>();

  // Track the target status based on the last lifecycle action
  const [pollTarget, setPollTarget] = useState<PodStatus>("running");

  // Determine if we should be polling based on current pod status
  // This is computed from the query result below
  const shouldPoll = (pod: { status: PodStatus } | undefined) =>
    pod && TRANSITIONAL_STATUSES.includes(pod.status);

  // Handle lifecycle actions with appropriate polling targets
  const handleAction = useCallback(
    async (action: ActionType) => {
      try {
        // Set the appropriate target status for polling
        if (action === "stop") {
          setPollTarget("stopped");
        } else if (action === "delete" || action === "destroyK8s") {
          // Wait for cache invalidation before navigating to prevent stale data on list page
          if (id) {
            await queryClient.removeQueries({ queryKey: queryKeys.pods.detail(id) });
            await queryClient.invalidateQueries({ queryKey: queryKeys.pods.all });
          }
          // Navigate away after successful delete/destroy since pod no longer exists
          navigate("/pods");
          return;
        } else {
          setPollTarget("running");
        }
        // Note: mutations already invalidate queries via onSuccess, no need for refetch()
      } catch {
        // Errors from mutations bubble up here but are handled via mutation state in UI
        // No need to log - error is displayed to user through action error UI
      }
    },
    [id, navigate, queryClient]
  );

  // Hooks must be called before any conditional returns
  // Use the integrated polling in usePod instead of separate usePollPodStatus
  const {
    data: pod,
    isLoading: podLoading,
    error: podError,
  } = usePod(id || "", {
    shouldPoll: !!id,
    targetStatus: pollTarget,
  });
  const { data: clusters, error: clustersError } = useClusters();

  return (
    <AuthenticatedLayout>
      {podLoading ? (
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="flex items-center justify-center py-12">
            <Spinner size="lg" />
          </div>
        </main>
      ) : podError || !pod ? (
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <div className="bg-danger-muted border border-border-danger rounded-lg p-6 text-center">
            <h2 className="text-lg font-semibold text-danger mb-2">Pod not found</h2>
            <p className="text-danger mb-4">
              The pod you're looking for doesn't exist or you don't have access to it.
            </p>
            <Link
              to="/pods"
              className="px-4 py-2 bg-primary text-on-primary rounded-md hover:bg-primary-hover transition-colors"
            >
              Back to Pods
            </Link>
          </div>
        </main>
      ) : (
        <PodActionsProvider>
          <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
            {/* Breadcrumb */}
            <div className="mb-6">
              <Link
                to="/pods"
                className="text-sm text-content-muted hover:text-primary transition-colors"
              >
                ← Back to Pods
              </Link>
            </div>

            {/* Header */}
            <div className="flex items-start justify-between mb-8">
              <div>
                <h1 className="text-2xl font-bold text-content">{pod.name}</h1>
                <div className="flex items-center gap-3 mt-2">
                  <PodStatusBadge status={pod.status} />
                  {shouldPoll(pod) && (
                    <span className="text-sm text-primary">Polling for status updates...</span>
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
              <div className="mb-6 p-4 bg-primary-muted border border-primary rounded-lg">
                <p className="text-sm text-primary-active">{pod.status_message}</p>
              </div>
            )}

            {/* Details Grid */}
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
              {/* Main Info */}
              <div className="lg:col-span-2 space-y-6">
                <div className="bg-surface rounded-lg border border-border p-6">
                  <h2 className="text-lg font-semibold text-content mb-4">Configuration</h2>
                  <dl className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                    <div>
                      <dt className="text-sm font-medium text-content-muted">Image</dt>
                      <dd className="mt-1 text-sm text-content">{pod.image}</dd>
                    </div>
                    <div>
                      <dt className="text-sm font-medium text-content-muted">Port</dt>
                      <dd className="mt-1 text-sm text-content">{pod.port}</dd>
                    </div>
                    <div>
                      <dt className="text-sm font-medium text-content-muted">Subdomain</dt>
                      <dd className="mt-1 text-sm text-content">
                        {pod.subdomain ? `${pod.subdomain}.${config.domain}` : "Not set"}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-sm font-medium text-content-muted">Slug</dt>
                      <dd className="mt-1 text-sm text-content">{pod.slug}</dd>
                    </div>
                    {pod.namespace && (
                      <div>
                        <dt className="text-sm font-medium text-content-muted">Namespace</dt>
                        <dd className="mt-1 text-sm text-content">{pod.namespace}</dd>
                      </div>
                    )}
                  </dl>
                </div>

                {/* Environment Variables */}
                {Object.keys(pod.env_vars).length > 0 && (
                  <div className="bg-surface rounded-lg border border-border p-6">
                    <h2 className="text-lg font-semibold text-content mb-4">
                      Environment Variables
                    </h2>
                    <div className="space-y-2">
                      {Object.entries(pod.env_vars).map(([key, value]) => (
                        <div
                          key={key}
                          className="flex items-center gap-4 py-2 border-b border-border last:border-0"
                        >
                          <code className="text-sm font-mono text-primary-active bg-primary-muted px-2 py-1 rounded flex-shrink-0">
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
                <div className="bg-surface rounded-lg border border-border p-6">
                  <h2 className="text-lg font-semibold text-content mb-4">Resources</h2>
                  <dl className="space-y-3">
                    <div className="flex justify-between">
                      <dt className="text-sm text-content-muted">CPU</dt>
                      <dd className="text-sm font-medium text-content">{pod.cpu_cores} cores</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-sm text-content-muted">Memory</dt>
                      <dd className="text-sm font-medium text-content">{pod.memory_mb} MB</dd>
                    </div>
                    <div className="flex justify-between">
                      <dt className="text-sm text-content-muted">Storage</dt>
                      <dd className="text-sm font-medium text-content">
                        {pod.storage_gb > 0 ? `${pod.storage_gb} GB` : "None"}
                      </dd>
                    </div>
                  </dl>
                </div>

                {/* Cluster */}
                <ClusterInfo clusters={clusters} clusterId={pod.clusterId} />
                {clustersError && (
                  <div className="bg-warning-muted rounded-lg border border-border-warning p-4">
                    <p className="text-sm text-content-muted">Failed to load cluster details</p>
                  </div>
                )}

                {/* Timestamps */}
                <div className="bg-surface rounded-lg border border-border p-6">
                  <h2 className="text-lg font-semibold text-content mb-4">Timeline</h2>
                  <dl className="space-y-3 text-sm">
                    <div>
                      <dt className="text-content-muted">Created</dt>
                      <dd className="font-medium text-content">
                        {new Date(pod.inserted_at).toLocaleString()}
                      </dd>
                    </div>
                    <div>
                      <dt className="text-content-muted">Last Updated</dt>
                      <dd className="font-medium text-content">
                        {new Date(pod.updated_at).toLocaleString()}
                      </dd>
                    </div>
                  </dl>
                </div>
              </div>
            </div>
          </main>
        </PodActionsProvider>
      )}
    </AuthenticatedLayout>
  );
}
