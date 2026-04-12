import { useNavigate } from "react-router-dom";
import { useLogout } from "@/api/hooks";
import { useRequireAuth } from "@/features/auth";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { StatsGrid } from "@/features/dashboard/StatsGrid";
import { GettingStartedCard } from "@/features/dashboard/GettingStartedCard";

export function DashboardPage() {
  const { user, isLoading, isRedirecting } = useRequireAuth();
  const navigate = useNavigate();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();

  if (isLoading || isRedirecting) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="relative w-12 h-12">
          <div className="absolute inset-0 border-4 border-indigo-100 rounded-full" />
          <div className="absolute inset-0 border-4 border-indigo-600 rounded-full border-t-transparent animate-spin" />
        </div>
      </div>
    );
  }

  if (!user || isRedirecting) return null;

  const handleLogout = () => {
    logout(undefined, { onSuccess: () => navigate("/login") });
  };

  return (
    <div className="min-h-screen bg-gray-50">
      <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />

      <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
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
