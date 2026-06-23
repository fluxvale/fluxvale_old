import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

export interface Region {
  id: string;
  label: string;
  /** Short geographic tag, e.g. "US-East". */
  tag: string;
  /** Optional city name for context. */
  city?: string;
  /** Disabled (e.g. coming soon or out of capacity). */
  disabled?: boolean;
  /** Recommended/badge for the default region. */
  recommended?: boolean;
}

interface RegionPickerProps extends Omit<HTMLAttributes<HTMLDivElement>, "onChange"> {
  regions: Region[];
  value?: string;
  onChange?: (regionId: string) => void;
  defaultValue?: string;
}

/**
 * Grid of selectable region cards. Designed for the deploy wizard's
 * "choose region" step. Shows region tag, label, city, and an optional
 * "Recommended" or "Coming soon" badge.
 */
export function RegionPicker({
  regions,
  value,
  defaultValue,
  onChange,
  className,
  ...props
}: RegionPickerProps) {
  return (
    <div
      role="radiogroup"
      aria-label="Region"
      className={cn("grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-3", className)}
      {...props}
    >
      {regions.map((region) => {
        const selected = value !== undefined ? value === region.id : undefined;
        return (
          <RegionCard
            key={region.id}
            region={region}
            selected={selected}
            defaultChecked={defaultValue === region.id}
            onChange={() => onChange?.(region.id)}
          />
        );
      })}
    </div>
  );
}

interface RegionCardProps {
  region: Region;
  selected?: boolean;
  defaultChecked?: boolean;
  onChange?: () => void;
  children?: ReactNode;
}

function RegionCard({ region, selected, defaultChecked, onChange }: RegionCardProps) {
  // Avoid passing both `checked` and `defaultChecked` — React warns about
  // mixing controlled and uncontrolled inputs.
  /* istanbul ignore next -- uncontrolled mode (defaultValue) not used by any consumer yet */
  const radioProps = selected !== undefined ? { checked: selected } : { defaultChecked };

  return (
    <label
      className={cn(
        "group relative flex cursor-pointer flex-col gap-0.5 rounded-md border bg-surface px-3 py-2.5 text-sm transition-colors",
        "focus-within:ring-2 focus-within:ring-ring focus-within:ring-offset-2 focus-within:ring-offset-surface",
        region.disabled && "cursor-not-allowed opacity-50",
        selected && "border-primary bg-primary-muted",
        !selected && !region.disabled && "border-border-strong hover:bg-surface-sunken"
      )}
    >
      <input
        type="radio"
        name="region"
        value={region.id}
        disabled={region.disabled}
        onChange={onChange}
        className="sr-only"
        {...radioProps}
      />
      <div className="flex items-center justify-between gap-2">
        <span className="font-mono text-xs font-semibold uppercase tracking-wide text-content">
          {region.tag}
        </span>
        {region.recommended && !region.disabled && (
          <span className="rounded-full bg-success/10 px-1.5 py-0.5 text-[10px] font-medium uppercase tracking-wide text-success">
            Recommended
          </span>
        )}
        {region.disabled && (
          <span className="rounded-full bg-surface-sunken px-1.5 py-0.5 text-[10px] font-medium uppercase tracking-wide text-content-muted">
            Soon
          </span>
        )}
      </div>
      <span className="text-sm font-medium text-content">{region.label}</span>
      {region.city && <span className="text-xs text-content-muted">{region.city}</span>}
    </label>
  );
}
