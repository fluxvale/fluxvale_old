import { cn } from "@/lib/utils";
import { AlertCircle, Check, Loader2 } from "lucide-react";
import type { HTMLAttributes, ReactNode } from "react";

export type DeploymentStepStatus = "pending" | "active" | "done" | "error" | "skipped";

export interface DeploymentStep {
  key: string;
  label: ReactNode;
  /** Optional sub-text shown when the step is active or done. */
  detail?: ReactNode;
  status: DeploymentStepStatus;
}

interface DeploymentStepperProps extends Omit<HTMLAttributes<HTMLDivElement>, "title"> {
  steps: DeploymentStep[];
  /** Overall progress message shown at the top, e.g. "Deploying my-immich…". */
  title?: ReactNode;
}

const statusIcon: Record<DeploymentStepStatus, ReactNode> = {
  pending: <span className="block h-2 w-2 rounded-full bg-current opacity-30" />,
  active: <Loader2 className="h-4 w-4 animate-spin" aria-hidden="true" />,
  done: <Check className="h-4 w-4" aria-hidden="true" strokeWidth={3} />,
  error: <AlertCircle className="h-4 w-4" aria-hidden="true" />,
  skipped: <span className="block h-2 w-2 rotate-45 rounded-sm bg-current opacity-30" />,
};

const statusClass: Record<DeploymentStepStatus, string> = {
  pending: "text-content-subtle",
  active: "text-primary",
  done: "text-success",
  error: "text-danger",
  skipped: "text-content-subtle",
};

/**
 * Vertical timeline of deployment events. Unlike the generic `<Stepper>`,
 * each step has an explicit `status`, so it can show parallel failures
 * and skipped steps the way real deploys behave.
 */
export function DeploymentStepper({ steps, title, className, ...props }: DeploymentStepperProps) {
  return (
    <div className={cn("flex flex-col gap-3", className)} {...props}>
      {title && <div className="text-sm font-semibold text-content">{title}</div>}
      <ol className="flex flex-col">
        {steps.map((step, i) => {
          const isLast = i === steps.length - 1;
          const showConnector = !isLast && step.status !== "pending";
          return (
            <li key={step.key} className="flex gap-3">
              <div className="flex flex-col items-center">
                <span
                  className={cn(
                    "flex h-6 w-6 items-center justify-center rounded-full",
                    step.status === "done" && "bg-success/10",
                    step.status === "active" && "bg-primary/10",
                    step.status === "error" && "bg-danger/10",
                    statusClass[step.status]
                  )}
                >
                  {statusIcon[step.status]}
                </span>
                {!isLast && (
                  <span
                    aria-hidden
                    className={cn(
                      "w-0.5 grow-0 self-stretch",
                      showConnector ? "bg-border" : "bg-border/40"
                    )}
                    style={{ minHeight: "1.25rem" }}
                  />
                )}
              </div>
              <div className="flex flex-col gap-0.5 pb-3">
                <span
                  className={cn(
                    "text-sm leading-tight",
                    step.status === "pending"
                      ? "text-content-muted"
                      : step.status === "error"
                        ? "text-content font-medium"
                        : "text-content"
                  )}
                >
                  {step.label}
                </span>
                {step.detail && <span className="text-xs text-content-muted">{step.detail}</span>}
              </div>
            </li>
          );
        })}
      </ol>
    </div>
  );
}
