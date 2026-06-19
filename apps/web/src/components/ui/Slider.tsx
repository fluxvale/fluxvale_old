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
  React.ComponentPropsWithoutRef<typeof SliderPrimitive.Root> & {
    /**
     * Accessible label applied to the slider thumb (the `role="slider"` element).
     * The Radix Root is a role-less wrapper, so an `aria-label` set on `<Slider>`
     * itself would be ignored — the label must reach the thumb. Primarily for
     * single-thumb sliders; range sliders would need per-thumb labels.
     */
    thumbAriaLabel?: string;
    thumbAriaLabelledBy?: string;
  }
>(function Slider(
  { className, defaultValue, value, thumbAriaLabel, thumbAriaLabelledBy, ...props },
  ref
) {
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
          aria-label={thumbAriaLabel}
          aria-labelledby={thumbAriaLabelledBy}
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
