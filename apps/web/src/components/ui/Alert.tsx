import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

export type AlertVariant = "info" | "success" | "warning" | "danger" | "neutral";

interface AlertProps extends HTMLAttributes<HTMLDivElement> {
  variant?: AlertVariant;
  title?: string;
  icon?: ReactNode;
}

const variantClasses: Record<AlertVariant, string> = {
  info: "bg-primary-muted text-content",
  success: "bg-success/10 text-content",
  warning: "bg-warning/10 text-content",
  danger: "bg-danger/10 text-content",
  neutral: "bg-surface-sunken text-content",
};

const titleClasses: Record<AlertVariant, string> = {
  info: "text-primary-active",
  success: "text-success",
  warning: "text-warning",
  danger: "text-danger",
  neutral: "text-content",
};

export function Alert({
  variant = "info",
  title,
  icon,
  className,
  children,
  ...props
}: AlertProps) {
  return (
    <div
      role="alert"
      className={cn("flex gap-3 rounded-lg p-4", variantClasses[variant], className)}
      {...props}
    >
      {icon && <span className="mt-0.5 shrink-0">{icon}</span>}
      <div className="flex flex-col gap-1">
        {title && <p className={cn("text-sm font-semibold", titleClasses[variant])}>{title}</p>}
        {children && <div className="text-sm text-content">{children}</div>}
      </div>
    </div>
  );
}
