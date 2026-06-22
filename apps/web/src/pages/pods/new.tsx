import { useSearchParams } from "react-router-dom";
import { useRequireAuth } from "@/features/auth";
import { CreatePodForm } from "@/features/pods";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { Card } from "@/components/ui/Card";
import { PageHeader } from "@/components/ui/PageHeader";

export function NewPodPage() {
  useRequireAuth();
  const [searchParams] = useSearchParams();
  const initialAppId = searchParams.get("app") ?? undefined;

  return (
    <AuthenticatedLayout>
      <main className="max-w-3xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {/* Header */}
        <PageHeader
          className="mb-8"
          title="Create New Pod"
          description="Deploy a containerized application to the cluster"
        />

        {/* Form */}
        <Card className="p-6">
          <CreatePodForm initialAppId={initialAppId} />
        </Card>
      </main>
    </AuthenticatedLayout>
  );
}
