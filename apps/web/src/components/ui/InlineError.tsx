import { cn } from "@/lib/utils";
import { AlertTriangle } from "lucide-react";
import type { HTMLAttributes, ReactNode } from "react";

interface InlineErrorProps extends HTMLAttributes<HTMLParagraphElement> {
  children: ReactNode;
  withIcon?: boolean;
}

/**
 * Compact inline error message for use inside forms or below controls.
 * For larger surface-level alerts, use `<Alert variant="danger">`.
 */
export function InlineError({ children, className, withIcon = true, ...props }: InlineErrorProps) {
  return (
    <p
      role="alert"
      className={cn("flex items-start gap-1.5 text-xs text-danger", className)}
      {...props}
    >
      {withIcon && (
        <AlertTriangle className="mt-0.5 h-3 w-3 shrink-0" aria-hidden strokeWidth={2.5} />
      )}
      <span className="leading-tight">{children}</span>
    </p>
  );
}
