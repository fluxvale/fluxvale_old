import { useRequireAuth } from "@/features/auth";
import { usePods } from "@/api/hooks";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { PageHeader } from "@/components/ui/PageHeader";
import { StatsGrid } from "@/features/dashboard/StatsGrid";
import { GettingStartedCard } from "@/features/dashboard/GettingStartedCard";

export function DashboardPage() {
  const { user } = useRequireAuth();
  const { data: pods, isLoading } = usePods();

  return (
    <AuthenticatedLayout>
      <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <PageHeader
          className="mb-8"
          title="Welcome back!"
          description="Here's what's happening with your applications."
        />

        <StatsGrid pods={pods} isLoading={isLoading} />
        <GettingStartedCard email={user?.email ?? ""} pods={pods} isLoading={isLoading} />
      </main>
    </AuthenticatedLayout>
  );
}
