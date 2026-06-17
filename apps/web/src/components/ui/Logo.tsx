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
      viewBox="0 0 512 512"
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
          x1="96"
          y1="80"
          x2="416"
          y2="432"
          gradientUnits="userSpaceOnUse"
        >
          <stop stopColor="#8B5CF6" />
          <stop offset="0.55" stopColor="#6366F1" />
          <stop offset="1" stopColor="#22D3EE" />
        </linearGradient>
      </defs>
      <path
        d="M118 402L161 226C179 153 232 110 306 110H414C400 160 369 190 319 190H225C205 190 190 201 185 221L181 238C213 219 249 213 292 219C331 224 366 218 397 199C385 249 346 282 291 282H198L170 402H118Z"
        fill={`url(#${gradientId})`}
      />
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
