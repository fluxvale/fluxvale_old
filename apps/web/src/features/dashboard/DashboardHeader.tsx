import { LogOut } from "lucide-react";
import type { User } from "@/api/hooks";
import { Avatar } from "@/components/ui/Avatar";
import { Button } from "@/components/ui/Button";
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
                  <Avatar name={user.email} size="md" />
                </>
              ) : (
                <Avatar size="md" />
              )}
              <Button
                variant="ghost"
                size="sm"
                onClick={onLogout}
                disabled={isLoggingOut}
                title="Sign out"
                aria-label="Sign out"
              >
                <LogOut className="w-4 h-4" aria-hidden="true" />
              </Button>
            </div>
          </div>
        </div>
      </div>
    </header>
  );
}
