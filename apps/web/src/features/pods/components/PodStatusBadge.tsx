import type { PodStatus } from "@/api/pod-types";
import { cn } from "@/lib/utils";

interface PodStatusBadgeProps {
  status: PodStatus;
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
    classes: "bg-blue-50 text-blue-700",
    dotClasses: "bg-blue-500 animate-pulse",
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
  stopping: {
    label: "Stopping",
    classes: "bg-orange-50 text-orange-700",
    dotClasses: "bg-orange-500 animate-pulse",
  },
  error: {
    label: "Error",
    classes: "bg-red-50 text-red-700",
    dotClasses: "bg-red-500",
  },
};

export function PodStatusBadge({ status, className }: PodStatusBadgeProps) {
  const config = statusConfig[status];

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
