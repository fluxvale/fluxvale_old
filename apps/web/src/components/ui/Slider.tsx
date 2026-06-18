import { cn } from "@/lib/utils";
import * as SliderPrimitive from "@radix-ui/react-slider";
import { forwardRef } from "react";

/**
 * Single-value or range slider.
 * - Single: `<Slider defaultValue={[50]} />` (one thumb)
 * - Range: `<Slider defaultValue={[25, 75]} />` (two thumbs)
 *
 * The number of thumbs is inferred from `value` / `defaultValue` length.
 */
export const Slider = forwardRef<
  React.ElementRef<typeof SliderPrimitive.Root>,
  React.ComponentPropsWithoutRef<typeof SliderPrimitive.Root>
>(function Slider({ className, defaultValue, value, ...props }, ref) {
  const source = value ?? defaultValue ?? [0];
  const thumbCount = Array.isArray(source) ? source.length : 1;

  return (
    <SliderPrimitive.Root
      ref={ref}
      defaultValue={defaultValue}
      value={value}
      className={cn(
        "relative flex w-full touch-none select-none items-center",
        "disabled:opacity-50 disabled:cursor-not-allowed",
        className
      )}
      {...props}
    >
      <SliderPrimitive.Track className="relative h-1.5 w-full grow overflow-hidden rounded-full bg-surface-sunken">
        <SliderPrimitive.Range className="absolute h-full bg-primary" />
      </SliderPrimitive.Track>
      {Array.from({ length: thumbCount }).map((_, i) => (
        <SliderPrimitive.Thumb
          key={i}
          className={cn(
            "block h-4 w-4 rounded-full border border-primary bg-surface shadow-sm transition-colors",
            "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-surface",
            "disabled:pointer-events-none"
          )}
        />
      ))}
    </SliderPrimitive.Root>
  );
});
