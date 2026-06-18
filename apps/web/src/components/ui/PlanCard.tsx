import { cn } from "@/lib/utils";
import { Check } from "lucide-react";
import type { HTMLAttributes, ReactNode } from "react";
import { Badge } from "./Badge";
import { Button } from "./Button";

export interface PlanFeature {
  /** Feature label. Must be unique within a plan (used as the list key). */
  label: string;
  included: boolean;
}

export interface Plan {
  id: string;
  name: string;
  /** Price string, e.g. "$19", "Free". */
  price: ReactNode;
  /** Cadence, e.g. "/mo", "/yr". */
  cadence?: string;
  description?: string;
  features: PlanFeature[];
  /** Render this plan with `primary` highlight (recommended plan). */
  featured?: boolean;
  /** Override the CTA label, e.g. "Current plan", "Upgrade", "Downgrade". */
  ctaLabel?: string;
  ctaDisabled?: boolean;
}

interface PlanCardProps extends Omit<HTMLAttributes<HTMLDivElement>, "onSelect"> {
  plan: Plan;
  onSelect?: (planId: string) => void;
  /** Optional badge text for the featured plan (e.g. "Most popular"). */
  featuredBadge?: ReactNode;
}

/**
 * Pricing/plan card. Use a small grid of 3 `PlanCard`s for a pricing
 * section. The `featured` plan is visually elevated with `primary` CTA.
 */
export function PlanCard({
  plan,
  onSelect,
  featuredBadge = "Most popular",
  className,
  ...props
}: PlanCardProps) {
  return (
    <div
      data-featured={plan.featured ? "true" : undefined}
      className={cn(
        "relative flex flex-col gap-4 rounded-lg border bg-surface p-6",
        plan.featured ? "border-primary shadow-lg ring-1 ring-primary/30" : "border-border",
        className
      )}
      {...props}
    >
      {plan.featured && (
        <div className="absolute -top-3 left-6">
          <Badge variant="primary">{featuredBadge}</Badge>
        </div>
      )}
      <div className="flex flex-col gap-1">
        <h3 className="text-lg font-semibold text-content">{plan.name}</h3>
        {plan.description && <p className="text-sm text-content-muted">{plan.description}</p>}
      </div>
      <div className="flex items-baseline gap-1">
        <span className="text-3xl font-semibold tracking-tight text-content tabular-nums">
          {plan.price}
        </span>
        {plan.cadence && <span className="text-sm text-content-muted">{plan.cadence}</span>}
      </div>
      <Button
        variant={plan.featured ? "primary" : "secondary"}
        className="w-full"
        disabled={plan.ctaDisabled}
        onClick={() => onSelect?.(plan.id)}
      >
        {plan.ctaLabel ?? "Choose plan"}
      </Button>
      <ul className="flex flex-col gap-2 border-t border-border pt-4 text-sm">
        {plan.features.map((feature) => (
          <li
            key={feature.label}
            className={cn(
              "flex items-start gap-2",
              feature.included ? "text-content" : "text-content-subtle line-through"
            )}
          >
            <Check
              className={cn(
                "mt-0.5 h-4 w-4 shrink-0",
                feature.included ? "text-success" : "text-content-subtle"
              )}
              aria-hidden="true"
              strokeWidth={3}
            />
            <span>{feature.label}</span>
          </li>
        ))}
      </ul>
    </div>
  );
}
