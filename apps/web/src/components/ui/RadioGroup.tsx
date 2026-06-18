import { cn } from "@/lib/utils";
import * as RadioGroupPrimitive from "@radix-ui/react-radio-group";
import { Circle } from "lucide-react";
import { forwardRef } from "react";

export const RadioGroup = forwardRef<
  React.ElementRef<typeof RadioGroupPrimitive.Root>,
  React.ComponentPropsWithoutRef<typeof RadioGroupPrimitive.Root>
>(function RadioGroup({ className, ...props }, ref) {
  return <RadioGroupPrimitive.Root ref={ref} className={cn("grid gap-2", className)} {...props} />;
});

export type RadioSize = "sm" | "md";

interface RadioGroupItemProps extends React.ComponentPropsWithoutRef<
  typeof RadioGroupPrimitive.Item
> {
  size?: RadioSize;
}

const sizeClasses: Record<RadioSize, string> = {
  sm: "h-4 w-4",
  md: "h-5 w-5",
};

const dotSize: Record<RadioSize, string> = {
  sm: "h-1.5 w-1.5",
  md: "h-2 w-2",
};

/**
 * A single radio button. Must be a child of `<RadioGroup>`.
 */
export const RadioGroupItem = forwardRef<
  React.ElementRef<typeof RadioGroupPrimitive.Item>,
  RadioGroupItemProps
>(function RadioGroupItem({ className, size = "md", ...props }, ref) {
  return (
    <RadioGroupPrimitive.Item
      ref={ref}
      className={cn(
        "aspect-square shrink-0 rounded-full border border-border-strong bg-surface text-primary shadow-xs",
        "transition-colors",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-surface",
        "disabled:cursor-not-allowed disabled:opacity-50",
        "data-[state=checked]:border-primary",
        sizeClasses[size],
        className
      )}
      {...props}
    >
      <RadioGroupPrimitive.Indicator className="flex items-center justify-center">
        <Circle className={cn("fill-current text-current", dotSize[size])} strokeWidth={0} />
      </RadioGroupPrimitive.Indicator>
    </RadioGroupPrimitive.Item>
  );
});

/**
 * Convenience wrapper: a labelled radio option (radio + label side-by-side).
 */
interface RadioOptionProps extends Omit<
  React.ComponentPropsWithoutRef<typeof RadioGroupPrimitive.Item>,
  "size"
> {
  label: string;
  description?: string;
  size?: RadioSize;
}

export function RadioOption({
  value,
  label,
  description,
  disabled,
  size = "md",
  className,
  ...props
}: RadioOptionProps) {
  return (
    <label
      className={cn(
        "flex items-start gap-2.5",
        disabled ? "cursor-not-allowed opacity-50" : "cursor-pointer",
        className
      )}
    >
      <RadioGroupItem value={value} size={size} disabled={disabled} {...props} />
      <div className="flex flex-col">
        <span className="text-sm font-medium text-content leading-tight">{label}</span>
        {description && <span className="text-xs text-content-muted mt-0.5">{description}</span>}
      </div>
    </label>
  );
}
