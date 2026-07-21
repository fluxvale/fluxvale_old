import { Link } from "react-router-dom";
import type { ReactNode } from "react";
import { LogIn } from "lucide-react";
import { Logo } from "@/components/ui/Logo";
import { Button } from "@/components/ui/Button";

/**
 * Business identity shown in the public footer. Single source of truth so
 * swapping to a Registered Entity (LLC/Ltd/etc.) later is a one-place edit.
 *
 * TODO(bzf.9): confirm founder country before Dodo submission. Currently
 * inferred from "Stripe unavailable in PH" (bzf epic context).
 */
export const BUSINESS_IDENTITY = {
  legalName: "FluxVale",
  operatorName: "Terence Ponce",
  country: "Philippines",
  contactEmail: "hello@fluxvale.com",
  websiteUrl: "https://fluxvale.com",
  githubUrl: "https://github.com/FluxVale/fluxvale",
} as const;

/**
 * Shared layout for public (unauthenticated) pages: the marketing landing
 * page and the legal pages. Renders the FluxVale header (logo + sign-in CTA)
 * and a footer with legal nav, contact, and business identity.
 *
 * Authenticated pages use `AuthenticatedLayout` instead.
 */
interface PublicLayoutProps {
  children: ReactNode;
}

export function PublicLayout({ children }: PublicLayoutProps) {
  const year = new Date().getFullYear();

  return (
    <div className="min-h-screen bg-surface flex flex-col">
      <header className="border-b border-border">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <Link to="/" aria-label="FluxVale home">
            <Logo />
          </Link>
          <Button variant="ghost" size="sm" asChild>
            <Link to="/login">
              <LogIn className="w-4 h-4" aria-hidden="true" />
              Sign in
            </Link>
          </Button>
        </div>
      </header>

      <main className="flex-1">{children}</main>

      <footer className="border-t border-border bg-surface">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 py-8 flex flex-col gap-6">
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <Link to="/" aria-label="FluxVale home">
              <Logo />
            </Link>
            <nav aria-label="Footer" className="flex flex-wrap gap-x-6 gap-y-2 text-sm">
              <Link
                to="/privacy"
                className="text-content-muted hover:text-content transition-colors"
              >
                Privacy
              </Link>
              <Link to="/terms" className="text-content-muted hover:text-content transition-colors">
                Terms
              </Link>
              <Link
                to="/refund"
                className="text-content-muted hover:text-content transition-colors"
              >
                Refund
              </Link>
              <a
                href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
                className="text-content-muted hover:text-content transition-colors"
              >
                {BUSINESS_IDENTITY.contactEmail}
              </a>
              <a
                href={BUSINESS_IDENTITY.githubUrl}
                className="text-content-muted hover:text-content transition-colors"
                target="_blank"
                rel="noreferrer"
              >
                GitHub
              </a>
            </nav>
          </div>
          <p className="text-sm text-content-muted">
            &copy; {year} {BUSINESS_IDENTITY.legalName} &middot; Operated by{" "}
            {BUSINESS_IDENTITY.operatorName}, {BUSINESS_IDENTITY.country}
          </p>
        </div>
      </footer>
    </div>
  );
}
