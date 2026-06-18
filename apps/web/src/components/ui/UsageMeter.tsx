import { cn } from "@/lib/utils";
import type { HTMLAttributes } from "react";

export type UsageMeterTone = "primary" | "success" | "warning" | "danger";

interface UsageMeterProps extends HTMLAttributes<HTMLDivElement> {
  /** Current usage value. */
  value: number;
  /** Maximum value. Defaults to 100. */
  max?: number;
  label?: string;
  /** Right-aligned summary, e.g. "8.4 / 10 pods". */
  detail?: string;
  /** Tone override; otherwise auto-picked from percentage. */
  tone?: UsageMeterTone;
  /** Render value as a fraction (max:default); otherwise as percentage. */
  format?: "percent" | "fraction";
}

function autoTone(pct: number): UsageMeterTone {
  if (pct >= 90) return "danger";
  if (pct >= 75) return "warning";
  return "success";
}

const toneColors: Record<UsageMeterTone, string> = {
  primary: "bg-primary",
  success: "bg-success",
  warning: "bg-warning",
  danger: "bg-danger",
};

/**
 * Horizontal usage bar with optional label/detail. Used for quota
 * readouts ("8 / 10 pods", "84 / 100 GB") in sidebars and headers.
 */
export function UsageMeter({
  value,
  max = 100,
  label,
  detail,
  tone,
  format = "percent",
  className,
  ...props
}: UsageMeterProps) {
  const safeMax = max > 0 ? max : 1;
  const fraction = Math.max(0, Math.min(1, value / safeMax));
  const pct = fraction * 100;
  const effectiveTone = tone ?? autoTone(pct);
  const display = format === "percent" ? `${Math.round(pct)}%` : `${value} / ${max}`;

  return (
    <div className={cn("flex flex-col gap-1", className)} {...props}>
      {(label || detail) && (
        <div className="flex items-center justify-between text-xs">
          {label && <span className="font-medium text-content">{label}</span>}
          {detail && <span className="tabular-nums text-content-muted">{detail}</span>}
        </div>
      )}
      <div
        className="h-1.5 w-full overflow-hidden rounded-full bg-surface-sunken"
        role="progressbar"
        aria-valuenow={value}
        aria-valuemin={0}
        aria-valuemax={safeMax}
        aria-label={label}
      >
        <div
          className={cn(
            "h-full rounded-full transition-all duration-500",
            toneColors[effectiveTone]
          )}
          style={{ width: `${pct}%` }}
        />
      </div>
      {!detail && (
        <div className="text-right text-xs tabular-nums text-content-muted">{display}</div>
      )}
    </div>
  );
}
