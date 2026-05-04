import type { PodStatus } from "@/api/pod-types";
import { cn } from "@/lib/utils";

interface PodStatusBadgeProps {
  status: PodStatus | string;
  className?: string;
}

const statusConfig: Record<PodStatus, { label: string; classes: string; dotClasses: string }> = {
  pending: {
    label: "Pending",
    classes: "bg-gray-100 text-gray-700",
    dotClasses: "bg-gray-400",
  },
  deploying: {
    label: "Deploying",
    classes: "bg-indigo-50 text-indigo-700",
    dotClasses: "bg-indigo-500 animate-pulse",
  },
  running: {
    label: "Running",
    classes: "bg-green-50 text-green-700",
    dotClasses: "bg-green-500",
  },
  stopped: {
    label: "Stopped",
    classes: "bg-amber-50 text-amber-700",
    dotClasses: "bg-amber-500",
  },
  error: {
    label: "Error",
    classes: "bg-red-50 text-red-700",
    dotClasses: "bg-red-500",
  },
};

// Fallback config for unknown statuses
const fallbackConfig = {
  label: "Unknown",
  classes: "bg-gray-100 text-gray-500",
  dotClasses: "bg-gray-300",
};

export function PodStatusBadge({ status, className }: PodStatusBadgeProps) {
  const config = statusConfig[status as PodStatus] ?? fallbackConfig;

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
