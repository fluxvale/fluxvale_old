import { useState } from "react";
import { Globe, Plus } from "lucide-react";
import { useDomains } from "@/api/hooks";
import { Card } from "@/components/ui/Card";
import { Button } from "@/components/ui/Button";
import { CopyField } from "@/components/ui/CopyField";
import { EmptyState } from "@/components/ui/EmptyState";
import { Alert } from "@/components/ui/Alert";
import { config } from "@/config";
import { AddDomainDialog } from "./AddDomainDialog";
import { DomainRow } from "./DomainRow";

interface DomainCardProps {
  podId: string;
  /** The pod's built-in subdomain (e.g. "hidden-waterfall-4821"). */
  subdomain: string;
}

/**
 * Domains section for the pod detail page. Shows the pod's primary subdomain
 * (copyable) and the custom-domain add/verify/remove flow. Custom-domain
 * controls are gated on the pod being runnable; callers should only render
 * this for running pods.
 */
export function DomainCard({ podId, subdomain }: DomainCardProps) {
  const [addOpen, setAddOpen] = useState(false);
  const {
    data: domains,
    isLoading,
    isError,
    refetch,
  } = useDomains(podId, {
    shouldPoll: true,
  });

  const primaryUrl = subdomain ? `https://${subdomain}.${config.domain}` : "";
  const cnameTarget = subdomain ? `${subdomain}.${config.domain}` : "";

  return (
    <Card className="p-6">
      <div className="flex items-center justify-between mb-4">
        <h2 className="text-lg font-semibold text-content">Domains</h2>
        <Button
          type="button"
          variant="secondary"
          size="sm"
          onClick={() => setAddOpen(true)}
          disabled={!subdomain}
        >
          <Plus className="h-3.5 w-3.5" aria-hidden="true" />
          Add custom domain
        </Button>
      </div>

      {primaryUrl && (
        <div className="mb-6">
          <CopyField value={primaryUrl} label="App URL" hint="Your pod's built-in address." />
        </div>
      )}

      <h3 className="text-sm font-medium text-content mb-2">Custom domains</h3>
      {isLoading ? (
        <p className="text-sm text-content-muted py-6 text-center">Loading domains...</p>
      ) : isError ? (
        <Alert variant="danger" className="flex items-center justify-between">
          <span>Couldn't load custom domains.</span>
          <Button type="button" variant="ghost" size="sm" onClick={() => refetch()}>
            Retry
          </Button>
        </Alert>
      ) : domains && domains.length > 0 ? (
        <div>
          {domains.map((domain) => (
            <DomainRow key={domain.id} domain={domain} podId={podId} />
          ))}
        </div>
      ) : (
        <EmptyState
          icon={<Globe className="h-5 w-5" aria-hidden="true" />}
          title="No custom domains"
          description="Add your own domain to serve this pod over HTTPS."
        />
      )}

      {subdomain && (
        <AddDomainDialog
          isOpen={addOpen}
          onOpenChange={setAddOpen}
          podId={podId}
          cnameTarget={cnameTarget}
        />
      )}
    </Card>
  );
}
