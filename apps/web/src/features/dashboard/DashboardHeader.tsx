import type { User } from "@/api/hooks";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";
import { Logo } from "@/components/ui/Logo";

interface DashboardHeaderProps {
  user: User | null;
  isLoggingOut: boolean;
  onLogout: () => void;
}

export function DashboardHeader({ user, isLoggingOut, onLogout }: DashboardHeaderProps) {
  return (
    <header className="bg-surface border-b border-border sticky top-0 z-10">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div className="flex justify-between items-center h-16">
          <Logo />

          <div className="flex items-center gap-4">
            <div className="flex items-center gap-3 pl-4 border-l border-border">
              {user ? (
                <>
                  <div className="text-right hidden sm:block">
                    <p className="text-sm font-semibold text-content">{user.email}</p>
                    <p className="text-xs font-medium text-content-muted">Free Plan</p>
                  </div>
                  <div className="w-9 h-9 bg-primary-muted rounded-full flex items-center justify-center">
                    <span className="text-sm font-medium text-primary">
                      {user.email.charAt(0).toUpperCase()}
                    </span>
                  </div>
                </>
              ) : (
                <div className="w-9 h-9 bg-surface-sunken rounded-full flex items-center justify-center">
                  <span className="text-sm font-medium text-content-subtle">?</span>
                </div>
              )}
              <button
                onClick={onLogout}
                disabled={isLoggingOut}
                className="p-2 text-content-muted hover:text-content hover:bg-surface-sunken rounded-lg transition-colors disabled:opacity-50"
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
