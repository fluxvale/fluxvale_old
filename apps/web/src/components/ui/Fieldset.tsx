import { cn } from "@/lib/utils";
import { forwardRef, type HTMLAttributes, type ReactNode } from "react";

interface FieldsetProps extends HTMLAttributes<HTMLFieldSetElement> {
  legend: ReactNode;
  description?: ReactNode;
  children: ReactNode;
}

/**
 * Grouping primitive for related form fields. Renders a native <fieldset>
 * with a styled <legend> and optional description. Use for sections inside
 * a single form (e.g. "Network settings", "Resource limits").
 */
export const Fieldset = forwardRef<HTMLFieldSetElement, FieldsetProps>(function Fieldset(
  { legend, description, children, className, ...props },
  ref
) {
  return (
    <fieldset ref={ref} className={cn("flex flex-col gap-4", className)} {...props}>
      <div className="flex flex-col gap-0.5">
        <legend className="text-sm font-semibold text-content">{legend}</legend>
        {description && <p className="text-xs text-content-muted">{description}</p>}
      </div>
      <div className="flex flex-col gap-4">{children}</div>
    </fieldset>
  );
});

interface FieldsetRowProps extends HTMLAttributes<HTMLDivElement> {
  children: ReactNode;
}

/**
 * Horizontal layout for sibling fields inside a Fieldset. Collapses to a
 * stack below the `md` breakpoint.
 */
export function FieldsetRow({ children, className, ...props }: FieldsetRowProps) {
  return (
    <div className={cn("grid grid-cols-1 gap-4 md:grid-cols-2", className)} {...props}>
      {children}
    </div>
  );
}
