import type { PodStatus } from "@/api/pod-types";
import { Badge, type BadgeVariant } from "@/components/ui/Badge";

interface PodStatusBadgeProps {
  status: PodStatus;
  className?: string;
}

const statusVariant: Record<PodStatus, BadgeVariant> = {
  pending: "neutral",
  deploying: "primary",
  running: "success",
  stopped: "warning",
  error: "danger",
};

const statusLabel: Record<PodStatus, string> = {
  pending: "Pending",
  deploying: "Deploying",
  running: "Running",
  stopped: "Stopped",
  error: "Error",
};

export function PodStatusBadge({ status, className }: PodStatusBadgeProps) {
  return (
    <Badge variant={statusVariant[status] ?? "neutral"} dot className={className}>
      {statusLabel[status] ?? "Unknown"}
    </Badge>
  );
}
