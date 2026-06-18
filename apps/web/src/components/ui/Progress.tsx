import { cn } from "@/lib/utils";

export type ProgressSize = "sm" | "md" | "lg";

interface ProgressProps {
  /** 0–100. Omit for an indeterminate bar. */
  value?: number;
  size?: ProgressSize;
  label?: string;
  showValue?: boolean;
  className?: string;
}

const sizeClasses: Record<ProgressSize, string> = {
  sm: "h-1",
  md: "h-1.5",
  lg: "h-2.5",
};

export function Progress({
  value,
  size = "md",
  label,
  showValue = false,
  className,
}: ProgressProps) {
  const isIndeterminate = value === undefined;
  const clamped = Math.max(0, Math.min(100, value ?? 0));

  return (
    <div className={cn("flex flex-col gap-1.5", className)}>
      {(label || showValue) && (
        <div className="flex items-center justify-between">
          {label && <span className="text-sm font-medium text-content">{label}</span>}
          {showValue && !isIndeterminate && (
            <span className="text-sm tabular-nums text-content-muted">{clamped}%</span>
          )}
        </div>
      )}
      <div
        role="progressbar"
        aria-valuemin={isIndeterminate ? undefined : 0}
        aria-valuemax={isIndeterminate ? undefined : 100}
        aria-valuenow={isIndeterminate ? undefined : clamped}
        aria-label={label}
        className={cn(
          "relative w-full overflow-hidden rounded-full bg-surface-sunken",
          sizeClasses[size]
        )}
      >
        {isIndeterminate ? (
          <div
            className="absolute top-0 h-full rounded-full bg-primary"
            style={{ animation: "fv-progress-indeterminate 1.2s cubic-bezier(.4,0,.2,1) infinite" }}
          />
        ) : (
          <div
            className="h-full rounded-full bg-primary transition-[width] duration-300 ease-out"
            style={{ width: `${clamped}%` }}
          />
        )}
      </div>
    </div>
  );
}
