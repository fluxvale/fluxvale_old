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
      viewBox="0 0 48 48"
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
          x1="6"
          y1="4"
          x2="40"
          y2="44"
          gradientUnits="userSpaceOnUse"
        >
          <stop stopColor="#8B5CF6" />
          <stop offset="0.5" stopColor="#6366F1" />
          <stop offset="1" stopColor="#22D3EE" />
        </linearGradient>
      </defs>
      <g fill={`url(#${gradientId})`}>
        <rect x="9" y="5" width="11" height="38" rx="5.5" />
        <path d="M20 5 L31 5 C35.5 5 39 7.5 39 11.5 C39 15.5 35.5 18 31 18 L20 18 Z" />
        <path d="M20 20 L29 20 C33 20 36 22.5 36 26 C36 29.5 33 32 29 32 L20 32 Z" />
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
