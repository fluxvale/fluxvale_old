import { useRequireAuth } from "@/features/auth";
import { usePods } from "@/api/hooks";
import { AuthenticatedLayout } from "@/components/layout/AuthenticatedLayout";
import { StatsGrid } from "@/features/dashboard/StatsGrid";
import { GettingStartedCard } from "@/features/dashboard/GettingStartedCard";

export function DashboardPage() {
  const { user } = useRequireAuth();
  const { data: pods, isLoading } = usePods();

  if (!user) return null;

  return (
    <AuthenticatedLayout>
      <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div className="mb-8">
          <h1 className="text-3xl font-bold text-gray-900 tracking-tight">Welcome back!</h1>
          <p className="text-gray-700 mt-2 text-lg">
            Here&apos;s what&apos;s happening with your applications.
          </p>
        </div>

        <StatsGrid pods={pods} isLoading={isLoading} />
        <GettingStartedCard email={user.email} pods={pods} isLoading={isLoading} />
      </main>
    </AuthenticatedLayout>
  );
}
