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

/**
 * Flux Stream mark — amber squircle holding a double forward chevron
 * ("apps in continuous flux"). Solid colour: never recolour, skew, or
 * square the corners. The squircle fills with the semantic primary token
 * so it tracks light/dark themes automatically.
 */
export function Logo({ variant = "full", size = "md", className }: LogoProps) {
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
      <rect x="2" y="2" width="44" height="44" rx="12" fill="var(--color-primary)" />
      <path
        d="M13 16 L23 24 L13 32"
        fill="none"
        stroke="var(--on-primary)"
        strokeWidth="3.4"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M23 16 L33 24 L23 32"
        fill="none"
        stroke="var(--on-primary)"
        strokeWidth="3.4"
        strokeLinecap="round"
        strokeLinejoin="round"
        opacity="0.55"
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
        <span className={cn("font-bold leading-none tracking-tight", wordmarkSizes[size])}>
          <span className="sr-only">FluxVale</span>
          <span aria-hidden="true">
            <span className="text-content">Flux</span>
            <span className="text-primary">Vale</span>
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
