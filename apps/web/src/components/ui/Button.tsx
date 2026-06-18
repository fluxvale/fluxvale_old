import { Slot } from "@radix-ui/react-slot";
import { cn } from "@/lib/utils";
import type { ButtonHTMLAttributes, ReactNode } from "react";

export type ButtonVariant = "primary" | "secondary" | "danger" | "ghost";
export type ButtonSize = "sm" | "md" | "lg";

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: ButtonVariant;
  size?: ButtonSize;
  children: ReactNode;
  isLoading?: boolean;
  loadingText?: string;
  /** Render as the merged child element instead of a `<button>`. Use for router `<Link>` or `<a>` CTAs. */
  asChild?: boolean;
}

const variantClasses: Record<ButtonVariant, string> = {
  primary:
    "bg-primary text-on-primary hover:bg-primary-hover disabled:bg-primary-muted disabled:cursor-not-allowed",
  secondary:
    "bg-surface-sunken text-content border border-border hover:bg-surface-raised disabled:opacity-50 disabled:cursor-not-allowed",
  danger:
    "bg-danger text-on-primary hover:bg-danger-hover disabled:opacity-50 disabled:cursor-not-allowed",
  ghost:
    "bg-transparent text-content hover:bg-surface-sunken disabled:bg-transparent disabled:text-content-subtle disabled:cursor-not-allowed",
};

const sizeClasses: Record<ButtonSize, string> = {
  sm: "px-2 py-1 text-sm",
  md: "px-4 py-2 text-base",
  lg: "px-6 py-3 text-lg",
};

export function Button({
  variant = "primary",
  size = "md",
  children,
  isLoading = false,
  loadingText,
  asChild = false,
  className,
  disabled,
  ...props
}: ButtonProps) {
  const Comp = asChild ? Slot : "button";
  return (
    <Comp
      className={cn(
        "inline-flex items-center justify-center rounded-md font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-surface",
        variantClasses[variant],
        sizeClasses[size],
        className
      )}
      disabled={disabled || isLoading}
      {...props}
    >
      {asChild ? children : isLoading ? loadingText || "Loading..." : children}
    </Comp>
  );
}
