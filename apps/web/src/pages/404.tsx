import { Link } from "react-router-dom";
import { Icon } from "@/components/ui/Icon";

export function NotFoundPage() {
  return (
    <div className="min-h-screen bg-slate-50 flex items-center justify-center p-4">
      <div className="text-center max-w-md">
        <div className="mb-8">
          <div className="w-32 h-32 bg-slate-200 rounded-full flex items-center justify-center mx-auto mb-4">
            <span className="text-6xl font-bold text-slate-400">404</span>
          </div>
        </div>

        <h1 className="text-3xl font-bold text-slate-900 mb-4">Page not found</h1>
        <p className="text-slate-600 mb-8">
          Sorry, we couldn&apos;t find the page you&apos;re looking for. It might have been moved or
          deleted.
        </p>

        <div className="flex flex-col sm:flex-row gap-3 justify-center">
          <Link
            to="/"
            className="inline-flex items-center justify-center gap-2 px-6 py-3 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
          >
            <Icon name="home" />
            Go Home
          </Link>
          <Link
            to="/login"
            className="inline-flex items-center justify-center gap-2 px-6 py-3 border border-slate-200 hover:border-slate-300 text-slate-700 font-medium rounded-lg transition-colors"
          >
            <Icon name="sign-in" />
            Sign In
          </Link>
        </div>

        <p className="mt-8 text-sm text-slate-400">Need help? Contact Support</p>
      </div>
    </div>
  );
}
