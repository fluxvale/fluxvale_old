import { cn } from "@/lib/utils";
import type { HTMLAttributes } from "react";

/**
 * Loading placeholder. Renders a muted, gently-pulsing block the same
 * shape as the content that will eventually load. Tune with `className`
 * (e.g. `h-4 w-24 rounded`).
 *
 * Set `pulse={false}` for static placeholders inside skeletons that are
 * already inside an animated container.
 */
interface SkeletonProps extends HTMLAttributes<HTMLDivElement> {
  pulse?: boolean;
}

export function Skeleton({ className, pulse = true, ...props }: SkeletonProps) {
  return (
    <div
      aria-hidden
      className={cn("rounded-sm bg-surface-sunken", pulse && "animate-pulse", className)}
      {...props}
    />
  );
}
