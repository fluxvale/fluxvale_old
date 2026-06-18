import { cn } from "@/lib/utils";
import { forwardRef, type ButtonHTMLAttributes } from "react";

export type SwitchSize = "sm" | "md";

interface SwitchProps extends Omit<ButtonHTMLAttributes<HTMLButtonElement>, "onChange" | "value"> {
  checked: boolean;
  onCheckedChange: (checked: boolean) => void;
  label?: string;
  size?: SwitchSize;
}

const trackSize: Record<SwitchSize, string> = {
  sm: "h-5 w-9",
  md: "h-6 w-11",
};

const thumbSize: Record<SwitchSize, string> = {
  sm: "h-4 w-4",
  md: "h-5 w-5",
};

const thumbTranslate: Record<SwitchSize, string> = {
  sm: "translate-x-4",
  md: "translate-x-5",
};

export const Switch = forwardRef<HTMLButtonElement, SwitchProps>(function Switch(
  { checked, onCheckedChange, label, size = "md", className, disabled, ...props },
  ref
) {
  return (
    <button
      ref={ref}
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      disabled={disabled}
      onClick={() => onCheckedChange(!checked)}
      className={cn(
        "relative inline-flex shrink-0 cursor-pointer items-center rounded-full transition-colors",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-surface",
        "disabled:cursor-not-allowed disabled:opacity-50",
        trackSize[size],
        checked ? "bg-primary" : "bg-surface-sunken",
        className
      )}
      {...props}
    >
      <span
        className={cn(
          "inline-block transform rounded-full bg-surface shadow-sm transition-transform duration-150 ease-in-out",
          thumbSize[size],
          size === "sm" ? "translate-x-0.5" : "translate-x-1",
          checked && thumbTranslate[size]
        )}
      />
    </button>
  );
});
