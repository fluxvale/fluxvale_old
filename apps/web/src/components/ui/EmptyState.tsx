import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

interface EmptyStateProps extends HTMLAttributes<HTMLDivElement> {
  icon?: ReactNode;
  title: string;
  description?: ReactNode;
  action?: ReactNode;
}

/**
 * Placeholder shown when a list, table, or page has no data. Pair with
 * a clear `action` (the thing the user should do next) — empty states
 * without an action are dead-ends.
 */
export function EmptyState({
  icon,
  title,
  description,
  action,
  className,
  ...props
}: EmptyStateProps) {
  return (
    <div
      className={cn(
        "flex flex-col items-center justify-center gap-3 rounded-lg border border-dashed border-border-strong px-6 py-12 text-center",
        className
      )}
      {...props}
    >
      {icon && (
        <div className="flex h-12 w-12 items-center justify-center rounded-full bg-surface-sunken text-content-subtle">
          {icon}
        </div>
      )}
      <div className="flex flex-col gap-1 max-w-md">
        <h3 className="text-base font-semibold text-content">{title}</h3>
        {description && <p className="text-sm text-content-muted">{description}</p>}
      </div>
      {action && <div className="mt-2">{action}</div>}
    </div>
  );
}
