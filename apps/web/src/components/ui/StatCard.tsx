import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

interface StatCardProps extends HTMLAttributes<HTMLDivElement> {
  label: string;
  value: ReactNode;
  /** Optional delta. Pass e.g. { value: "+12%", tone: "up" } */
  delta?: { value: string; tone: "up" | "down" | "neutral" };
  icon?: ReactNode;
  footer?: ReactNode;
}

const deltaTone: Record<NonNullable<StatCardProps["delta"]>["tone"], string> = {
  up: "text-success",
  down: "text-danger",
  neutral: "text-content-muted",
};

/**
 * Compact KPI / metric tile for dashboards. Pairs a labelled value with an
 * optional trend delta and an icon. Use `<Card>` if you need a generic
 * container; this is specifically for single-metric readouts.
 */
export function StatCard({
  label,
  value,
  delta,
  icon,
  footer,
  className,
  ...props
}: StatCardProps) {
  return (
    <div
      className={cn(
        "flex flex-col gap-2 rounded-lg border border-border bg-surface p-4",
        className
      )}
      {...props}
    >
      <div className="flex items-center justify-between">
        <span className="text-xs font-medium uppercase tracking-wide text-content-muted">
          {label}
        </span>
        {icon && <span className="text-content-subtle">{icon}</span>}
      </div>
      <div className="flex items-baseline gap-2">
        <span className="text-2xl font-semibold tabular-nums tracking-tight text-content">
          {value}
        </span>
        {delta && (
          <span className={cn("text-xs font-medium tabular-nums", deltaTone[delta.tone])}>
            {delta.value}
          </span>
        )}
      </div>
      {footer && <div className="text-xs text-content-muted">{footer}</div>}
    </div>
  );
}
