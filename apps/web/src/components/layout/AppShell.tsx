import { Link, useLocation } from "react-router-dom";
import {
  Boxes,
  LayoutDashboard,
  LogOut,
  Moon,
  PanelLeftClose,
  PanelLeftOpen,
  Store,
  Sun,
} from "lucide-react";
import type { ReactNode } from "react";
import { useState } from "react";
import { Sidebar, type NavItem } from "@/components/ui/Sidebar";
import { Logo } from "@/components/ui/Logo";
import { Avatar } from "@/components/ui/Avatar";
import { Button } from "@/components/ui/Button";
import { cn } from "@/lib/utils";
import { useTheme } from "@/hooks/useTheme";
import type { User } from "@/api/hooks";

interface AppShellProps {
  user: User;
  isLoggingOut: boolean;
  onLogout: () => void;
  children: ReactNode;
}

const NAV: NavItem[] = [
  {
    key: "dashboard",
    label: "Dashboard",
    href: "/",
    icon: <LayoutDashboard className="h-4 w-4" aria-hidden="true" />,
  },
  {
    key: "pods",
    label: "Pods",
    href: "/pods",
    icon: <Boxes className="h-4 w-4" aria-hidden="true" />,
  },
  {
    key: "catalog",
    label: "Catalog",
    href: "/catalog",
    icon: <Store className="h-4 w-4" aria-hidden="true" />,
  },
];

function ThemeToggle() {
  const { theme, toggleTheme } = useTheme();
  const isDark = theme === "dark";
  return (
    <Button
      variant="ghost"
      size="sm"
      onClick={toggleTheme}
      aria-label={isDark ? "Switch to light mode" : "Switch to dark mode"}
      title="Toggle theme"
    >
      {isDark ? (
        <Sun className="h-4 w-4" aria-hidden="true" />
      ) : (
        <Moon className="h-4 w-4" aria-hidden="true" />
      )}
    </Button>
  );
}

export function AppShell({ user, isLoggingOut, onLogout, children }: AppShellProps) {
  const { pathname } = useLocation();

  // Start collapsed on narrow screens (the collapsible-rail behavior in scope).
  const [collapsed, setCollapsed] = useState(
    () =>
      typeof window !== "undefined" &&
      typeof window.matchMedia === "function" &&
      window.matchMedia("(max-width: 767px)").matches
  );

  const isActive = (href: string) => (href === "/" ? pathname === "/" : pathname.startsWith(href));

  return (
    <div className="bg-surface-sunken md:flex">
      <Sidebar
        collapsed={collapsed}
        className="sticky top-0 h-screen"
        header={
          <div
            className={cn("flex items-center", collapsed ? "justify-center" : "justify-between")}
          >
            {!collapsed && <Logo />}
            <Button
              variant="ghost"
              size="sm"
              onClick={() => setCollapsed((c) => !c)}
              aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
              aria-expanded={!collapsed}
            >
              {collapsed ? (
                <PanelLeftOpen className="h-4 w-4" aria-hidden="true" />
              ) : (
                <PanelLeftClose className="h-4 w-4" aria-hidden="true" />
              )}
            </Button>
          </div>
        }
        groups={[{ items: NAV }]}
        renderItem={(item) => {
          const active = isActive(item.href!);
          return (
            <Link
              to={item.href!}
              aria-current={active ? "page" : undefined}
              className={cn(
                "flex items-center gap-2.5 rounded-md px-2 py-1.5 text-sm transition-colors",
                "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-surface",
                collapsed && "justify-center px-0",
                active
                  ? "bg-primary-muted font-medium text-primary"
                  : "text-content-muted hover:bg-surface-sunken hover:text-content"
              )}
            >
              <span className="shrink-0 text-content-subtle" aria-hidden="true">
                {item.icon}
              </span>
              {!collapsed && <span className="flex-1 truncate">{item.label}</span>}
            </Link>
          );
        }}
        footer={
          <div className="flex flex-col gap-2">
            <div className={cn(!collapsed && "flex justify-end")}>
              <ThemeToggle />
            </div>
            <div className="flex items-center gap-2">
              <Avatar name={user.email} size="sm" />
              {!collapsed && (
                <div className="min-w-0 flex-1">
                  <p className="truncate text-sm font-medium text-content">{user.email}</p>
                  <p className="text-xs text-content-muted">Free Plan</p>
                </div>
              )}
              <Button
                variant="ghost"
                size="sm"
                onClick={onLogout}
                disabled={isLoggingOut}
                title="Sign out"
                aria-label="Sign out"
              >
                <LogOut className="h-4 w-4" aria-hidden="true" />
              </Button>
            </div>
          </div>
        }
      />
      <div className="min-w-0 flex-1">{children}</div>
    </div>
  );
}
