import { Link } from "react-router-dom";
import type { User } from "@/api/hooks";
import { Icon } from "@/components/ui/Icon";

interface DashboardHeaderProps {
  user: User;
  isLoggingOut: boolean;
  onLogout: () => void;
}

export function DashboardHeader({ user, isLoggingOut, onLogout }: DashboardHeaderProps) {
  return (
    <header className="bg-white border-b border-gray-200 sticky top-0 z-10">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div className="flex justify-between items-center h-16">
          <div className="flex items-center gap-2">
            <div className="w-8 h-8 bg-indigo-600 rounded-lg flex items-center justify-center">
              <Icon name="lightning" className="w-5 h-5 text-white" />
            </div>
            <span className="text-xl font-bold text-gray-900">FluxVale</span>
          </div>

          <nav className="hidden md:flex items-center gap-1">
            <Link
              to="/"
              className="px-3 py-2 text-sm font-medium text-gray-700 hover:text-gray-900 hover:bg-gray-100 rounded-lg transition-colors"
            >
              Dashboard
            </Link>
            <Link
              to="/apps"
              className="px-3 py-2 text-sm font-medium text-gray-700 hover:text-gray-900 hover:bg-gray-100 rounded-lg transition-colors"
            >
              Apps
            </Link>
            <Link
              to="/pods"
              className="px-3 py-2 text-sm font-medium text-gray-700 hover:text-gray-900 hover:bg-gray-100 rounded-lg transition-colors"
            >
              Pods
            </Link>
            <Link
              to="/settings"
              className="px-3 py-2 text-sm font-medium text-gray-700 hover:text-gray-900 hover:bg-gray-100 rounded-lg transition-colors"
            >
              Settings
            </Link>
          </nav>

          <div className="flex items-center gap-4">
            <div className="flex items-center gap-3 pl-4 border-l border-gray-200">
              <div className="text-right hidden sm:block">
                <p className="text-sm font-semibold text-gray-900">{user.email}</p>
                <p className="text-xs font-medium text-gray-600">Free Plan</p>
              </div>
              <div className="w-9 h-9 bg-indigo-100 rounded-full flex items-center justify-center">
                <span className="text-sm font-medium text-indigo-700">
                  {user.email.charAt(0).toUpperCase()}
                </span>
              </div>
              <button
                onClick={onLogout}
                disabled={isLoggingOut}
                className="p-2 text-gray-500 hover:text-gray-700 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-50"
                title="Sign out"
              >
                <Icon name="log-out" />
              </button>
            </div>
          </div>
        </div>
      </div>
    </header>
  );
}
