import { useEffect, useState } from "react";
import { DeploymentStepper, type DeploymentStep } from "@/components/ui/DeploymentStepper";
import type { PodStatus, PodAttributes } from "@/api/pod-types";

interface PodDeployStepperProps {
  pod: Pick<PodAttributes, "name" | "status" | "deployed_at">;
}

function formatElapsed(seconds: number): string {
  if (seconds < 60) return `${seconds}s`;
  const m = Math.floor(seconds / 60);
  const s = seconds % 60;
  if (m < 60) return s > 0 ? `${m}m ${s}s` : `${m}m`;
  const h = Math.floor(m / 60);
  const remM = m % 60;
  return remM > 0 ? `${h}h ${remM}m` : `${h}h`;
}

function useElapsedSeconds(start: Date | null): number {
  const [elapsed, setElapsed] = useState(() =>
    start ? Math.floor((Date.now() - start.getTime()) / 1000) : 0
  );
  useEffect(() => {
    if (!start) return;
    const id = setInterval(() => {
      setElapsed(Math.floor((Date.now() - start.getTime()) / 1000));
    }, 1000);
    return () => clearInterval(id);
  }, [start]);
  return elapsed;
}

function buildSteps(status: PodStatus): DeploymentStep[] {
  const atOrPast = (target: PodStatus) => {
    const order: PodStatus[] = ["pending", "deploying", "starting", "running", "stopped"];
    const idx = order.indexOf(status);
    const targetIdx = order.indexOf(target);
    return idx > targetIdx;
  };
  const isStartPhase = (target: PodStatus) => status === target;

  const stepStatus = (target: PodStatus): DeploymentStep["status"] => {
    if (status === "error")
      return isStartPhase("starting") || atOrPast("starting") ? "error" : "active";
    if (atOrPast(target)) return "done";
    if (isStartPhase(target)) return "active";
    return "pending";
  };

  return [
    { key: "create", label: "Create pod record", status: "done" },
    {
      key: "deploy",
      label: "Apply Kubernetes manifests",
      status: stepStatus("deploying"),
    },
    {
      key: "health",
      label: "Wait for health probes",
      status: status === "error" ? "error" : stepStatus("starting"),
    },
    {
      key: "live",
      label: "Pod is live",
      status: status === "running" || status === "stopped" ? "done" : "pending",
    },
  ];
}

export function PodDeployStepper({ pod }: PodDeployStepperProps) {
  if (pod.status === "running" || pod.status === "stopped") return null;

  const deployedAt = pod.deployed_at ? new Date(pod.deployed_at) : null;
  const title = pod.status === "error" ? "Deploy failed" : `Deploying ${pod.name}…`;
  const steps = buildSteps(pod.status);

  return <PodDeployStepperInner title={title} steps={steps} deployedAt={deployedAt} />;
}

function PodDeployStepperInner({
  title,
  steps,
  deployedAt,
}: {
  title: string;
  steps: DeploymentStep[];
  deployedAt: Date | null;
}) {
  const elapsed = useElapsedSeconds(deployedAt);
  return (
    <div>
      <DeploymentStepper title={title} steps={steps} />
      {deployedAt && (
        <p className="text-xs text-content-muted mt-2">Started {formatElapsed(elapsed)} ago</p>
      )}
    </div>
  );
}
