import { cn } from "@/lib/utils";
import type { HTMLAttributes } from "react";

export type ResourceGaugeTone = "primary" | "success" | "warning" | "danger";

interface ResourceGaugeProps extends HTMLAttributes<HTMLDivElement> {
  /** Fraction used (0–1). 0.75 = 75%. */
  value: number;
  label: string;
  /** Optional sub-label, e.g. "1.8 / 4 cores". */
  detail?: string;
  size?: "sm" | "md" | "lg";
  /** Force a tone; otherwise auto-picked from value thresholds. */
  tone?: ResourceGaugeTone;
}

const sizes: Record<NonNullable<ResourceGaugeProps["size"]>, string> = {
  sm: "h-16 w-16",
  md: "h-24 w-24",
  lg: "h-32 w-32",
};

const labelSizes: Record<NonNullable<ResourceGaugeProps["size"]>, string> = {
  sm: "text-sm",
  md: "text-lg",
  lg: "text-2xl",
};

function autoTone(value: number): ResourceGaugeTone {
  if (value >= 0.9) return "danger";
  if (value >= 0.75) return "warning";
  return "success";
}

const toneColors: Record<ResourceGaugeTone, string> = {
  primary: "text-primary",
  success: "text-success",
  warning: "text-warning",
  danger: "text-danger",
};

/**
 * Circular SVG gauge for resource utilization (CPU / RAM / Disk).
 * Use `<UsageMeter>` for horizontal quota bars.
 */
export function ResourceGauge({
  value,
  label,
  detail,
  size = "md",
  tone,
  className,
  ...props
}: ResourceGaugeProps) {
  const v = Math.max(0, Math.min(1, value));
  const effectiveTone = tone ?? autoTone(v);

  // SVG geometry: radius 42, viewBox 100x100. Stroke 10px wide.
  const radius = 42;
  const circumference = 2 * Math.PI * radius;
  const dashOffset = circumference * (1 - v);

  return (
    <div className={cn("flex flex-col items-center gap-2", className)} {...props}>
      <div className={cn("relative grid place-items-center", sizes[size])}>
        <svg viewBox="0 0 100 100" className="h-full w-full -rotate-90">
          <circle
            cx="50"
            cy="50"
            r={radius}
            fill="none"
            stroke="currentColor"
            strokeWidth="10"
            className="text-surface-sunken"
          />
          <circle
            cx="50"
            cy="50"
            r={radius}
            fill="none"
            stroke="currentColor"
            strokeWidth="10"
            strokeLinecap="round"
            strokeDasharray={circumference}
            strokeDashoffset={dashOffset}
            className={cn("transition-all duration-500", toneColors[effectiveTone])}
          />
        </svg>
        <div className="absolute flex flex-col items-center leading-none">
          <span
            className={cn(
              "font-semibold tabular-nums tracking-tight",
              labelSizes[size],
              toneColors[effectiveTone]
            )}
          >
            {Math.round(v * 100)}%
          </span>
        </div>
      </div>
      <div className="flex flex-col items-center text-center">
        <span className="text-sm font-medium text-content">{label}</span>
        {detail && <span className="text-xs tabular-nums text-content-muted">{detail}</span>}
      </div>
    </div>
  );
}
