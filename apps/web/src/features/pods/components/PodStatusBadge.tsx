import type { PodStatus } from "@/api/pod-types";
import { cn } from "@/lib/utils";

interface PodStatusBadgeProps {
  status: PodStatus;
  className?: string;
}

// TODO(ma6.6): replace this local badge with `ui/Badge`. Color-only rename
// applied here so the sweep lands cleanly; structural replacement is .6.
const statusConfig: Record<PodStatus, { label: string; classes: string; dotClasses: string }> = {
  pending: {
    label: "Pending",
    classes: "bg-surface-sunken text-content-muted",
    dotClasses: "bg-content-subtle",
  },
  deploying: {
    label: "Deploying",
    classes: "bg-primary-muted text-primary-active",
    dotClasses: "bg-primary animate-pulse",
  },
  running: {
    label: "Running",
    classes: "bg-success-muted text-success",
    dotClasses: "bg-success",
  },
  stopped: {
    label: "Stopped",
    classes: "bg-warning-muted text-warning",
    dotClasses: "bg-warning",
  },
  error: {
    label: "Error",
    classes: "bg-danger-muted text-danger",
    dotClasses: "bg-danger",
  },
};

// Fallback config for unknown statuses
const fallbackConfig = {
  label: "Unknown",
  classes: "bg-surface-sunken text-content-muted",
  dotClasses: "bg-content-subtle",
};

export function PodStatusBadge({ status, className }: PodStatusBadgeProps) {
  const config = statusConfig[status] ?? fallbackConfig;

  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-sm font-medium",
        config.classes,
        className
      )}
    >
      <span className={cn("w-2 h-2 rounded-full", config.dotClasses)} />
      {config.label}
    </span>
  );
}
