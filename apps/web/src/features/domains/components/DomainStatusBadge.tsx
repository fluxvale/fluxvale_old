import type { DomainStatus } from "@/api/domain-types";
import { Badge, type BadgeVariant } from "@/components/ui/Badge";

interface DomainStatusBadgeProps {
  status: DomainStatus;
  className?: string;
}

const statusVariant: Record<DomainStatus, BadgeVariant> = {
  pending: "neutral",
  verified: "primary",
  active: "success",
  error: "danger",
};

const statusLabel: Record<DomainStatus, string> = {
  pending: "Pending",
  verified: "Verifying",
  active: "Active",
  error: "Error",
};

export function DomainStatusBadge({ status, className }: DomainStatusBadgeProps) {
  return (
    <Badge variant={statusVariant[status]} dot className={className}>
      {statusLabel[status]}
    </Badge>
  );
}
