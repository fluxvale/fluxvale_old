import { Link } from "react-router-dom";
import type { PodWithRelationships } from "@/api/pod-types";
import { config } from "@/config";
import { Card } from "@/components/ui/Card";
import { PodStatusBadge } from "./PodStatusBadge";
import { PodActions } from "./PodActions";

interface PodCardProps {
  pod: PodWithRelationships;
}

export function PodCard({ pod }: PodCardProps) {
  return (
    <Card className="p-5 hover:shadow-md transition-shadow">
      <div className="flex items-start justify-between">
        <div className="flex-1 min-w-0">
          <Link
            to={`/pods/${pod.id}`}
            className="text-lg font-semibold text-content hover:text-primary truncate block"
          >
            {pod.name}
          </Link>
          <p className="text-sm text-content-muted mt-1">
            {pod.image} · Port {pod.port}
          </p>
          {pod.subdomain && (
            <p className="text-sm text-content-subtle mt-1">
              {pod.status === "running" ? (
                <a
                  href={`https://${pod.subdomain}.${config.domain}`}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="text-primary hover:text-primary-active hover:underline"
                >
                  {pod.subdomain}.{config.domain}
                </a>
              ) : (
                "Not ready"
              )}
            </p>
          )}
        </div>
        <PodStatusBadge status={pod.status} className="ml-4 flex-shrink-0" />
      </div>

      <div className="mt-4 flex items-center justify-between">
        <div className="text-sm text-content-muted">
          {pod.cpu_cores} CPU · {pod.memory_mb} MB RAM
          {pod.storage_gb > 0 && ` · ${pod.storage_gb} GB storage`}
        </div>
        <PodActions pod={pod} size="sm" />
      </div>
    </Card>
  );
}
