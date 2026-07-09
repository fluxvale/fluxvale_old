import { useState } from "react";
import { RefreshCw, Trash2 } from "lucide-react";
import type { DomainAttributes } from "@/api/domain-types";
import { useVerifyDomain, useDeleteDomain } from "@/api/hooks";
import { Button } from "@/components/ui/Button";
import { Alert } from "@/components/ui/Alert";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { CopyButton } from "@/components/ui/CopyButton";
import { DomainStatusBadge } from "./DomainStatusBadge";

interface DomainRowProps {
  domain: DomainAttributes;
  podId: string;
}

/**
 * One custom domain row: name (+copy), TLS status, and verify/remove actions.
 * The status message from the backend (e.g. CNAME mismatch, cert failure) is
 * surfaced inline so the user knows what to fix.
 */
export function DomainRow({ domain, podId }: DomainRowProps) {
  const verifyDomain = useVerifyDomain();
  const deleteDomain = useDeleteDomain();
  const [confirmOpen, setConfirmOpen] = useState(false);

  const canVerify = domain.status === "pending" || domain.status === "error";
  const showMessage = domain.status_message && domain.status !== "active";

  return (
    <div className="flex flex-col gap-3 py-3 border-b border-border last:border-0">
      <div className="flex items-center justify-between gap-3">
        <div className="flex items-center gap-2 min-w-0">
          <code className="text-sm font-mono text-content truncate">{domain.name}</code>
          <CopyButton
            value={domain.name}
            label="domain name"
            showLabel={false}
            className="rounded p-1 hover:bg-surface-sunken"
          />
        </div>
        <div className="flex items-center gap-2 flex-shrink-0">
          <DomainStatusBadge status={domain.status} />
          {canVerify && (
            <Button
              type="button"
              variant="secondary"
              size="sm"
              onClick={() => verifyDomain.mutate({ id: domain.id, podId })}
              isLoading={verifyDomain.isPending}
              loadingText="..."
            >
              <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" />
              Verify DNS
            </Button>
          )}
          <Button
            type="button"
            variant="ghost"
            size="sm"
            onClick={() => setConfirmOpen(true)}
            disabled={deleteDomain.isPending}
            aria-label={`Remove ${domain.name}`}
          >
            <Trash2 className="h-3.5 w-3.5" aria-hidden="true" />
          </Button>
        </div>
      </div>

      {showMessage && (
        <Alert variant={domain.status === "error" ? "danger" : "warning"}>
          {domain.status_message}
        </Alert>
      )}

      {verifyDomain.isError && (
        <Alert variant="danger">
          {verifyDomain.error instanceof Error && verifyDomain.error.message
            ? verifyDomain.error.message
            : "Verification failed. Please try again."}
        </Alert>
      )}

      <ConfirmDialog
        isOpen={confirmOpen}
        title="Remove custom domain"
        message={`Remove ${domain.name}? TLS for this domain will be torn down.`}
        confirmLabel="Remove domain"
        confirmVariant="danger"
        onConfirm={() => {
          deleteDomain.mutate({ id: domain.id, podId }, { onSuccess: () => setConfirmOpen(false) });
        }}
        onCancel={() => setConfirmOpen(false)}
        isLoading={deleteDomain.isPending}
        error={
          deleteDomain.isError && deleteDomain.error instanceof Error
            ? deleteDomain.error.message
            : null
        }
      />
    </div>
  );
}
