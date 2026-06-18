import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

interface DescriptionListProps extends HTMLAttributes<HTMLDListElement> {
  /** Use "wide" for label widths up to 200px, "narrow" for ~120px. */
  labelWidth?: "narrow" | "wide";
  items: Array<{ term: ReactNode; description: ReactNode }>;
}

const labelWidths: Record<NonNullable<DescriptionListProps["labelWidth"]>, string> = {
  narrow: "min-w-32",
  wide: "min-w-48",
};

/**
 * Two-column key/value list for read-only metadata. Renders a real
 * <dl> with stacked <dt>/<dd> pairs that switch to grid on sm+ screens.
 * Use for "Pod details", "Plan summary", "Backup properties" panels.
 */
export function DescriptionList({
  items,
  labelWidth = "narrow",
  className,
  ...props
}: DescriptionListProps) {
  return (
    <dl
      className={cn("grid grid-cols-1 gap-x-4 gap-y-3 sm:grid-cols-[auto_1fr]", className)}
      {...props}
    >
      {items.map((item, i) => (
        <div key={i} className="contents">
          <dt className={cn("text-sm text-content-muted", labelWidths[labelWidth])}>{item.term}</dt>
          <dd className="text-sm font-medium text-content break-words">{item.description}</dd>
        </div>
      ))}
    </dl>
  );
}
