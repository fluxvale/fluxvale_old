import { Icon, type IconName } from "@/components/ui/Icon";

interface StatCardProps {
  icon: IconName;
  iconBg: string;
  iconColor: string;
  value: string;
  label: string;
}

export function StatCard({ icon, iconBg, iconColor, value, label }: StatCardProps) {
  return (
    <div className="bg-white rounded-xl border border-gray-200 p-6">
      <div className="mb-4">
        <div className={`p-2 ${iconBg} rounded-lg w-fit`}>
          <Icon name={icon} className={`w-5 h-5 ${iconColor}`} />
        </div>
      </div>
      <p className="text-3xl font-bold text-gray-900">{value}</p>
      <p className="text-sm font-medium text-gray-600">{label}</p>
    </div>
  );
}

export function StatsGrid() {
  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
      <StatCard
        icon="check-circle"
        iconBg="bg-green-100"
        iconColor="text-green-600"
        value="0"
        label="Active Apps"
      />
      <StatCard
        icon="lightning"
        iconBg="bg-blue-100"
        iconColor="text-blue-600"
        value="0"
        label="Running Pods"
      />
      <StatCard
        icon="time"
        iconBg="bg-purple-100"
        iconColor="text-purple-600"
        value="0h"
        label="Uptime (24h)"
      />
    </div>
  );
}
