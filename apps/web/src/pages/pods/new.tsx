import { useNavigate } from "react-router-dom";
import { useRequireAuth } from "@/features/auth";
import { useLogout } from "@/api/hooks";
import { CreatePodForm } from "@/features/pods";
import { DashboardHeader } from "@/features/dashboard/DashboardHeader";
import { Spinner } from "@/components/ui/Spinner";

export function NewPodPage() {
  const { user, isBlocked } = useRequireAuth();
  const navigate = useNavigate();
  const { mutate: logout, isPending: isLoggingOut } = useLogout();

  const handleLogout = () => {
    logout(undefined, {
      onSuccess: () => navigate("/login"),
    });
  };

  if (isBlocked || !user) {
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

  return (
    <div className="min-h-screen bg-gray-50">
      <DashboardHeader user={user} isLoggingOut={isLoggingOut} onLogout={handleLogout} />
      <main className="max-w-3xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {/* Header */}
        <div className="mb-8">
          <h1 className="text-2xl font-bold text-gray-900">Create New Pod</h1>
          <p className="text-gray-600 mt-1">Deploy a containerized application to the cluster</p>
        </div>

        {/* Form */}
        <div className="bg-white rounded-lg border border-gray-200 p-6">
          <CreatePodForm />
        </div>
      </main>
    </div>
  );
}
