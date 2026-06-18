import { Link } from "react-router-dom";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";
import type { PodWithRelationships } from "@/api/pod-types";

interface GettingStartedCardProps {
  email: string;
  pods: PodWithRelationships[] | undefined;
  isLoading: boolean;
}

export function GettingStartedCard({ email, pods, isLoading }: GettingStartedCardProps) {
  const hasPods = (pods?.length ?? 0) > 0;

  return (
    <div className="bg-surface rounded-xl border border-border p-8">
      <div className="flex items-start gap-4">
        <div className="p-3 bg-primary-muted rounded-xl">
          <Icon name="package" className="w-6 h-6 text-primary" />
        </div>
        <div className="flex-1">
          <h2 className="text-xl font-bold text-content mb-3">Get Started with FluxVale</h2>
          <p className="text-content-muted mb-4 leading-relaxed">
            You&apos;re now signed in as <span className="font-semibold text-content">{email}</span>
            .{" "}
            {hasPods
              ? "You have deployed applications ready to go."
              : "Your dashboard is ready for when you start deploying applications."}
          </p>
          {isLoading ? (
            <div className="h-10 bg-surface-sunken rounded-lg animate-pulse w-48" />
          ) : hasPods ? (
            <Link
              to="/pods"
              className="inline-flex items-center gap-2 px-4 py-2 bg-primary text-on-primary font-medium rounded-lg hover:bg-primary-hover transition-colors"
            >
              <Icon name="package" />
              View Your Apps
            </Link>
          ) : (
            <Link
              to="/pods/new"
              className="inline-flex items-center gap-2 px-4 py-2 bg-primary text-on-primary font-medium rounded-lg hover:bg-primary-hover transition-colors"
            >
              <Icon name="plus" />
              Deploy Your First App
            </Link>
          )}
        </div>
      </div>
    </div>
  );
}
