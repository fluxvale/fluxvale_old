import { Link } from "react-router-dom";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";

export function NotFoundPage() {
  return (
    <div className="min-h-screen bg-surface-sunken flex items-center justify-center p-4">
      <div className="text-center max-w-md">
        <div className="mb-8">
          <div className="w-32 h-32 bg-surface-strong rounded-full flex items-center justify-center mx-auto mb-4">
            <span className="text-6xl font-bold text-content-subtle">404</span>
          </div>
        </div>

        <h1 className="text-3xl font-bold text-content mb-4">Page not found</h1>
        <p className="text-content-muted mb-8">
          Sorry, we couldn&apos;t find the page you&apos;re looking for. It might have been moved or
          deleted.
        </p>

        <div className="flex flex-col sm:flex-row gap-3 justify-center">
          <Link
            to="/"
            className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-primary hover:bg-primary-hover text-on-primary font-medium rounded-lg transition-colors"
          >
            <Icon name="home" />
            Go Home
          </Link>
        </div>
      </div>
    </div>
  );
}
