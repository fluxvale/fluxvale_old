import { useMe } from "@/api/hooks";
import { Spinner } from "@/components/ui/Spinner";
import { HomePage } from "./home";
import { DashboardPage } from "./dashboard";

/**
 * Root route component (GitHub-style).
 *
 * Renders the dashboard for authenticated users and the public
 * marketing landing page for everyone else. A brief loading spinner
 * is shown while the session query resolves; on errors we fall back
 * to the landing page (mirrors useRequireAuth's stance of not
 * treating transient network failures as logged-out).
 */
export function RootPage() {
  const { data: user, isLoading } = useMe();

  if (isLoading) {
    return (
      <div className="min-h-screen bg-surface-sunken flex items-center justify-center">
        <Spinner size="lg" />
      </div>
    );
  }

  return user ? <DashboardPage /> : <HomePage />;
}
