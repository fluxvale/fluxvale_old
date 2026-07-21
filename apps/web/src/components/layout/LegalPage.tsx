import type { ReactNode } from "react";
import { AlertTriangle } from "lucide-react";
import { PublicLayout } from "./PublicLayout";
import { Alert } from "@/components/ui/Alert";

interface LegalPageProps {
  title: string;
  /** ISO date string (YYYY-MM-DD) for the "Last updated" stamp. */
  lastUpdated: string;
  /** Optional override of the draft banner; defaults to standard lawyer-review notice. */
  draftNotice?: string;
  children: ReactNode;
}

/**
 * Content shell for legal pages (Privacy, Terms, Refund). Wraps the page in
 * `PublicLayout` and renders a draft banner, the page title, last-updated
 * stamp, and a prose container for the legal text.
 *
 * The draft banner is intentionally prominent — these templates need lawyer
 * review before being relied on for compliance. Remove the banner only after
 * legal sign-off.
 */
export function LegalPage({
  title,
  lastUpdated,
  draftNotice = "This is a draft template. It has not been reviewed by a lawyer and is not legal advice. Consult a qualified attorney before relying on it for your business.",
  children,
}: LegalPageProps) {
  const formattedDate = new Date(lastUpdated).toLocaleDateString("en-US", {
    year: "numeric",
    month: "long",
    day: "numeric",
    timeZone: "UTC",
  });

  return (
    <PublicLayout>
      <article className="max-w-3xl mx-auto px-4 sm:px-6 lg:px-8 py-12 sm:py-16">
        <Alert
          variant="warning"
          className="mb-8"
          icon={<AlertTriangle className="w-4 h-4" aria-hidden="true" />}
          title="Draft — needs lawyer review"
        >
          {draftNotice}
        </Alert>

        <h1 className="text-3xl sm:text-4xl font-bold text-content tracking-tight">{title}</h1>
        <p className="mt-2 text-sm text-content-muted">Last updated: {formattedDate}</p>

        <div className="mt-8 space-y-6 text-content">{children}</div>
      </article>
    </PublicLayout>
  );
}
