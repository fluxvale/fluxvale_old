import type { ReactNode } from "react";
import { PublicLayout } from "./PublicLayout";

interface LegalPageProps {
  title: string;
  /** ISO date string (YYYY-MM-DD) for the "Last updated" stamp. */
  lastUpdated: string;
  children: ReactNode;
}

/**
 * Content shell for legal pages (Privacy, Terms, Refund, DMCA, AUP). Wraps the
 * page in `PublicLayout` and renders the page title, last-updated stamp, and a
 * prose container for the legal text.
 *
 * These pages are boilerplate templates. Have them reviewed by a qualified
 * attorney before relying on them for compliance — but the draft banner has
 * been removed so the pages present cleanly to payment gateway reviewers.
 */
export function LegalPage({ title, lastUpdated, children }: LegalPageProps) {
  const formattedDate = new Date(lastUpdated).toLocaleDateString("en-US", {
    year: "numeric",
    month: "long",
    day: "numeric",
    timeZone: "UTC",
  });

  return (
    <PublicLayout>
      <article className="max-w-3xl mx-auto px-4 sm:px-6 lg:px-8 py-12 sm:py-16">
        <h1 className="text-3xl sm:text-4xl font-bold text-content tracking-tight">{title}</h1>
        <p className="mt-2 text-sm text-content-muted">Last updated: {formattedDate}</p>

        <div className="mt-8 space-y-6 text-content">{children}</div>
      </article>
    </PublicLayout>
  );
}
