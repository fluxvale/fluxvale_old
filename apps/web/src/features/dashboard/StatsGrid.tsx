import { CheckCircle2, Clock, Zap } from "lucide-react";
import { StatCard } from "@/components/ui/StatCard";
import type { PodWithRelationships } from "@/api/pod-types";

interface StatsGridProps {
  pods: PodWithRelationships[] | undefined;
  isLoading: boolean;
}

export function StatsGrid({ pods, isLoading }: StatsGridProps) {
  const totalPods = pods?.length ?? 0;
  const runningPods = pods?.filter((p) => p.status === "running").length ?? 0;

  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
      <StatCard
        label="Total Pods"
        value={isLoading ? "—" : totalPods}
        icon={<CheckCircle2 className="w-4 h-4 text-success" aria-hidden="true" />}
      />
      <StatCard
        label="Running Pods"
        value={isLoading ? "—" : runningPods}
        icon={<Zap className="w-4 h-4 text-primary" aria-hidden="true" />}
      />
      <StatCard
        label="Uptime (coming soon)"
        value="N/A"
        icon={<Clock className="w-4 h-4 text-content-muted" aria-hidden="true" />}
      />
    </div>
  );
}
