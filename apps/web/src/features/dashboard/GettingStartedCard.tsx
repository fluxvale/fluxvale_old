import { Link } from "react-router-dom";
import { Package, Plus } from "lucide-react";
import { Card } from "@/components/ui/Card";
import { Button } from "@/components/ui/Button";
import type { PodWithRelationships } from "@/api/pod-types";

interface GettingStartedCardProps {
  email: string;
  pods: PodWithRelationships[] | undefined;
  isLoading: boolean;
}

export function GettingStartedCard({ email, pods, isLoading }: GettingStartedCardProps) {
  const hasPods = (pods?.length ?? 0) > 0;

  return (
    <Card className="p-8">
      <div className="flex items-start gap-4">
        <div className="p-3 bg-primary-muted rounded-xl">
          <Package className="w-6 h-6 text-primary" aria-hidden="true" />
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
            <Button asChild>
              <Link to="/pods">
                <Package className="w-4 h-4" aria-hidden="true" />
                View Your Apps
              </Link>
            </Button>
          ) : (
            <Button asChild>
              <Link to="/pods/new">
                <Plus className="w-4 h-4" aria-hidden="true" />
                Deploy Your First App
              </Link>
            </Button>
          )}
        </div>
      </div>
    </Card>
  );
}
