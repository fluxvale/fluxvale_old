import { Link } from "react-router-dom";
import { Boxes } from "lucide-react";
import { useRequireAuth } from "@/features/auth";
import { usePods } from "@/api/hooks";
import { TRANSITIONAL_POD_STATUSES } from "@/api/pod-types";
import { PodCard, PodActionsProvider } from "@/features/pods";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { Spinner } from "@/components/ui/Spinner";
import { Button } from "@/components/ui/Button";
import { Alert } from "@/components/ui/Alert";
import { EmptyState } from "@/components/ui/EmptyState";
import { PageHeader } from "@/components/ui/PageHeader";

export function PodListPage() {
  useRequireAuth();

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
    pods?.some((p) => TRANSITIONAL_POD_STATUSES.includes(p.status)) ?? false;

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
          <Alert variant="danger" title="Failed to load pods">
            <p className="mb-4">There was an error loading your pods. Please try again.</p>
            <Button variant="danger" onClick={() => refetch()}>
              Retry
            </Button>
          </Alert>
        </main>
      </AuthenticatedLayout>
    );
  }

  const isEmpty = !pods || pods.length === 0;

  return (
    <AuthenticatedLayout>
      <PodActionsProvider>
        <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          {/* Header */}
          <div className="mb-8">
            <PageHeader
              title="Your Pods"
              description="Manage your containerized applications"
              actions={
                <Button asChild>
                  <Link to="/pods/new">Create Pod</Link>
                </Button>
              }
            />
            {hasTransitionalPods && (
              <p className="text-sm text-primary mt-3">Polling for status updates...</p>
            )}
          </div>

          {/* Content */}
          {isEmpty ? (
            <EmptyState
              icon={<Boxes className="w-6 h-6" aria-hidden="true" />}
              title="No pods yet"
              description="Deploy your first containerized application to get started."
              action={
                <Button asChild>
                  <Link to="/pods/new">Deploy Your First App</Link>
                </Button>
              }
            />
          ) : (
            <div className="grid gap-4">
              {pods.map((pod) => (
                <PodCard key={pod.id} pod={pod} />
              ))}
            </div>
          )}
        </main>
      </PodActionsProvider>
    </AuthenticatedLayout>
  );
}
