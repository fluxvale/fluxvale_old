// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon, type IconName } from "@/components/ui/Icon";
import type { PodWithRelationships } from "@/api/pod-types";

interface StatCardProps {
  icon: IconName;
  iconBg: string;
  iconColor: string;
  value: string | number;
  label: string;
  isLoading?: boolean;
}

export function StatCard({ icon, iconBg, iconColor, value, label, isLoading }: StatCardProps) {
  return (
    <div className="bg-white rounded-xl border border-gray-200 p-6">
      <div className="mb-4">
        <div className={`p-2 ${iconBg} rounded-lg w-fit`}>
          <Icon name={icon} className={`w-5 h-5 ${iconColor}`} />
        </div>
      </div>
      <p className="text-3xl font-bold text-gray-900">{isLoading ? "—" : value}</p>
      <p className="text-sm font-medium text-gray-600">{label}</p>
    </div>
  );
}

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
        icon="check-circle"
        iconBg="bg-green-100"
        iconColor="text-green-600"
        value={totalPods}
        label="Total Pods"
        isLoading={isLoading}
      />
      <StatCard
        icon="lightning"
        iconBg="bg-blue-100"
        iconColor="text-blue-600"
        value={runningPods}
        label="Running Pods"
        isLoading={isLoading}
      />
      <StatCard
        icon="time"
        iconBg="bg-purple-100"
        iconColor="text-purple-600"
        value={isLoading ? "—" : "N/A"}
        label="Uptime (coming soon)"
        isLoading={false}
      />
    </div>
  );
}
