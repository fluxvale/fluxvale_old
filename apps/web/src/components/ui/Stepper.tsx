import { cn } from "@/lib/utils";
import { Check } from "lucide-react";
import type { HTMLAttributes, ReactNode } from "react";

export type StepperOrientation = "horizontal" | "vertical";

export interface StepperStep {
  /** Stable key. */
  key: string;
  label: ReactNode;
  description?: ReactNode;
}

interface StepperProps extends HTMLAttributes<HTMLOListElement> {
  steps: StepperStep[];
  /** Index (0-based) of the current step. */
  currentStep: number;
  /** Highest index reached — defaults to `currentStep`. Steps up to this
   *  index (exclusive) render as "complete". */
  completedThrough?: number;
  orientation?: StepperOrientation;
}

/**
 * Step indicator for multi-step flows (deploy wizard, onboarding).
 * Purely presentational — orchestrate the actual step content outside.
 */
export function Stepper({
  steps,
  currentStep,
  completedThrough,
  orientation = "horizontal",
  className,
  ...props
}: StepperProps) {
  const done = completedThrough ?? currentStep;
  return (
    <ol
      className={cn(
        orientation === "horizontal" ? "flex flex-row items-start gap-2" : "flex flex-col gap-1",
        className
      )}
      {...props}
    >
      {steps.map((step, i) => {
        const status: "complete" | "current" | "upcoming" =
          i < done ? "complete" : i === currentStep ? "current" : "upcoming";
        return (
          <StepperNode
            key={step.key}
            step={step}
            index={i}
            status={status}
            isLast={i === steps.length - 1}
            orientation={orientation}
          />
        );
      })}
    </ol>
  );
}

interface StepperNodeProps {
  step: StepperStep;
  index: number;
  status: "complete" | "current" | "upcoming";
  isLast: boolean;
  orientation: StepperOrientation;
}

function StepperNode({ step, index, status, isLast, orientation }: StepperNodeProps) {
  const circleClasses = {
    complete: "bg-primary text-on-primary border-primary",
    current: "bg-surface text-primary border-primary",
    upcoming: "bg-surface text-content-subtle border-border-strong",
  }[status];

  const labelClasses = {
    complete: "text-content",
    current: "text-content font-medium",
    upcoming: "text-content-muted",
  }[status];

  if (orientation === "horizontal") {
    return (
      <li className="flex flex-1 items-start gap-3">
        <span
          aria-current={status === "current" ? "step" : undefined}
          className={cn(
            "flex h-8 w-8 shrink-0 items-center justify-center rounded-full border-2 text-sm font-semibold transition-colors",
            circleClasses
          )}
        >
          {status === "complete" ? (
            <Check className="h-4 w-4" aria-hidden strokeWidth={3} />
          ) : (
            index + 1
          )}
        </span>
        <div className="flex flex-col gap-0.5">
          <span className={cn("text-sm leading-tight", labelClasses)}>{step.label}</span>
          {step.description && (
            <span className="text-xs text-content-muted">{step.description}</span>
          )}
        </div>
      </li>
    );
  }

  return (
    <li className="flex items-start gap-3">
      <div className="flex flex-col items-center">
        <span
          aria-current={status === "current" ? "step" : undefined}
          className={cn(
            "flex h-8 w-8 shrink-0 items-center justify-center rounded-full border-2 text-sm font-semibold transition-colors",
            circleClasses
          )}
        >
          {status === "complete" ? (
            <Check className="h-4 w-4" aria-hidden strokeWidth={3} />
          ) : (
            index + 1
          )}
        </span>
        {!isLast && (
          <span
            className="mt-1 w-0.5 grow-0 self-stretch bg-border"
            style={{ minHeight: "1rem" }}
          />
        )}
      </div>
      <div className="flex flex-col gap-0.5 pb-3">
        <span className={cn("text-sm leading-tight", labelClasses)}>{step.label}</span>
        {step.description && <span className="text-xs text-content-muted">{step.description}</span>}
      </div>
    </li>
  );
}
