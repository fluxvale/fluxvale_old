import type { ReactNode } from "react";
import { Logo } from "@/components/ui/Logo";

// Extract year once at module level to avoid re-computation in render
const CURRENT_YEAR = new Date().getFullYear();

interface AuthLayoutProps {
  children: ReactNode;
  title: string;
  subtitle?: string;
}

export function AuthLayout({ children, title, subtitle }: AuthLayoutProps) {
  return (
    <div className="min-h-screen bg-gradient-to-br from-surface-raised to-surface-sunken flex items-center justify-center p-4">
      <div className="w-full max-w-md">
        {/* Logo */}
        <div className="flex justify-center mb-8">
          <Logo />
        </div>

        {/* Card */}
        <div className="bg-surface rounded-2xl shadow-xl shadow-surface-strong/50 border border-border overflow-hidden">
          <div className="p-8">
            <div className="text-center mb-8">
              <h1 className="text-2xl font-semibold text-content mb-2">{title}</h1>
              {subtitle && <p className="text-content-muted">{subtitle}</p>}
            </div>
            {children}
          </div>
        </div>

        {/* Footer */}
        <p className="text-center text-sm text-content-subtle mt-8">
          © {CURRENT_YEAR} FluxVale. All rights reserved.
        </p>
      </div>
    </div>
  );
}
