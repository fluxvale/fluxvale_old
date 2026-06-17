import { useId } from "react";
import { cn } from "@/lib/utils";

type LogoVariant = "full" | "mark" | "tagline";
type LogoSize = "sm" | "md" | "lg";

interface LogoProps {
  variant?: LogoVariant;
  size?: LogoSize;
  className?: string;
}

const markSizes: Record<LogoSize, string> = {
  sm: "h-6 w-6",
  md: "h-8 w-8",
  lg: "h-12 w-12",
};

const wordmarkSizes: Record<LogoSize, string> = {
  sm: "text-base",
  md: "text-xl",
  lg: "text-2xl",
};

const taglineSizes: Record<LogoSize, string> = {
  sm: "text-xs",
  md: "text-sm",
  lg: "text-base",
};

export function Logo({ variant = "full", size = "md", className }: LogoProps) {
  const gradientId = useId();

  const mark = (
    <svg
      className={cn(markSizes[size], "shrink-0")}
      viewBox="0 0 32 32"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      role={variant === "mark" ? "img" : undefined}
      aria-label={variant === "mark" ? "FluxVale" : undefined}
      aria-hidden={variant !== "mark"}
    >
      {variant === "mark" && <title>FluxVale</title>}
      <defs>
        <linearGradient
          id={gradientId}
          x1="4"
          y1="4"
          x2="24"
          y2="28"
          gradientUnits="userSpaceOnUse"
        >
          <stop offset="0%" stopColor="#6366F1" />
          <stop offset="55%" stopColor="#8B5CF6" />
          <stop offset="100%" stopColor="#22D3EE" />
        </linearGradient>
      </defs>
      <g stroke={`url(#${gradientId})`} strokeLinecap="round" fill="none">
        <path d="M10 5 L10 27" strokeWidth="6" />
        <path d="M9 8.5 C14 6.5, 20 6.5, 24 9" strokeWidth="5.5" />
        <path d="M9 16 C13 14.5, 18 14.5, 21.5 16" strokeWidth="5" />
      </g>
    </svg>
  );

  if (variant === "mark") {
    return <span className={cn("inline-flex", className)}>{mark}</span>;
  }

  return (
    <div className={cn("flex items-center gap-2.5", className)}>
      {mark}
      <div className="flex flex-col">
        <span className={cn("font-bold leading-none", wordmarkSizes[size])}>
          <span className="sr-only">FluxVale</span>
          <span aria-hidden="true">
            <span className="text-content">Flux</span>
            <span className="bg-brand-gradient bg-clip-text text-transparent">Vale</span>
          </span>
        </span>
        {variant === "tagline" && (
          <span className={cn("mt-1 text-content-muted", taglineSizes[size])}>
            Effortless self-hosting for modern teams
          </span>
        )}
      </div>
    </div>
  );
}
