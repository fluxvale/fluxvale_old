import type { PodStatus } from "@/api/pod-types";
import { Badge, type BadgeVariant } from "@/components/ui/Badge";

interface PodStatusBadgeProps {
  status: PodStatus;
  className?: string;
}

const statusVariant: Record<PodStatus, BadgeVariant> = {
  pending: "neutral",
  deploying: "primary",
  starting: "primary",
  running: "success",
  stopped: "warning",
  error: "danger",
  deleting: "neutral",
};

const statusLabel: Record<PodStatus, string> = {
  pending: "Pending",
  deploying: "Deploying",
  starting: "Starting",
  running: "Running",
  stopped: "Stopped",
  error: "Error",
  deleting: "Deleting…",
};

export function PodStatusBadge({ status, className }: PodStatusBadgeProps) {
  return (
    <Badge variant={statusVariant[status]} dot className={className}>
      {statusLabel[status]}
    </Badge>
  );
}
