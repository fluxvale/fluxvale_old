import { cn } from "@/lib/utils";
import * as ToggleGroupPrimitive from "@radix-ui/react-toggle-group";
import { forwardRef, type ReactNode } from "react";

export type SegmentedControlSize = "sm" | "md";

export interface SegmentedControlProps extends Omit<
  React.ComponentPropsWithoutRef<"div">,
  "onChange" | "value" | "defaultValue"
> {
  size?: SegmentedControlSize;
  /** Controlled value (the active item's `value`, or "" when none is active). */
  value?: string;
  /** Uncontrolled initial value. */
  defaultValue?: string;
  /** Fired with the new value when the selection changes (or "" when cleared). */
  onValueChange?: (value: string) => void;
  disabled?: boolean;
  loop?: boolean;
  dir?: "ltr" | "rtl";
}

const sizeClasses: Record<SegmentedControlSize, string> = {
  sm: "h-8 text-xs",
  md: "h-10 text-sm",
};

/**
 * Single-select segmented control (iOS-style tabs that behave like radios).
 * Built on Radix ToggleGroup with `type="single"`. Use for choosing one of
 * a small number of mutually exclusive options ("Monthly / Yearly", "List /
 * Grid", etc.).
 */
export const SegmentedControl = forwardRef<HTMLDivElement, SegmentedControlProps>(
  function SegmentedControl({ className, size = "md", children, ...props }, ref) {
    return (
      <ToggleGroupPrimitive.Root
        ref={ref}
        type="single"
        className={cn(
          "inline-flex items-center gap-1 rounded-lg bg-surface-sunken p-1",
          sizeClasses[size],
          className
        )}
        {...props}
      >
        {children}
      </ToggleGroupPrimitive.Root>
    );
  }
);

interface SegmentedControlItemProps extends React.ComponentPropsWithoutRef<
  typeof ToggleGroupPrimitive.Item
> {
  children: ReactNode;
}

export const SegmentedControlItem = forwardRef<
  React.ElementRef<typeof ToggleGroupPrimitive.Item>,
  SegmentedControlItemProps
>(function SegmentedControlItem({ className, children, ...props }, ref) {
  return (
    <ToggleGroupPrimitive.Item
      ref={ref}
      className={cn(
        "inline-flex items-center justify-center whitespace-nowrap rounded-md px-3 font-medium transition-colors",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring",
        "hover:text-content text-content-muted",
        "data-[state=on]:bg-surface data-[state=on]:text-content data-[state=on]:shadow-xs",
        "disabled:cursor-not-allowed disabled:opacity-50",
        className
      )}
      {...props}
    >
      {children}
    </ToggleGroupPrimitive.Item>
  );
});
