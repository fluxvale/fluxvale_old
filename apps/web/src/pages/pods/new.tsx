import { useRequireAuth } from "@/features/auth";
import { CreatePodForm } from "@/features/pods";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";

export function NewPodPage() {
  useRequireAuth();

  return (
    <AuthenticatedLayout>
      <main className="max-w-3xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {/* Header */}
        <div className="mb-8">
          <h1 className="text-2xl font-bold text-content">Create New Pod</h1>
          <p className="text-content-muted mt-1">
            Deploy a containerized application to the cluster
          </p>
        </div>

        {/* Form */}
        <div className="bg-surface rounded-lg border border-border p-6">
          <CreatePodForm />
        </div>
      </main>
    </AuthenticatedLayout>
  );
}
