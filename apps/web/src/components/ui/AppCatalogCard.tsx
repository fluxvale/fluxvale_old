import { cn } from "@/lib/utils";
import { Star } from "lucide-react";
import type { HTMLAttributes, ReactNode } from "react";
import { Badge } from "./Badge";
import { Button } from "./Button";

export interface AppCatalogItem {
  id: string;
  name: string;
  /** Short tagline / category. */
  category: string;
  description: string;
  /** Optional app icon (image element, SVG, or letter avatar). */
  icon?: ReactNode;
  /** GitHub-style star count (just a number). */
  stars?: number;
  /** License label, e.g. "MIT", "AGPL-3.0". */
  license?: string;
  /** Latest available version. */
  version?: string;
  /** Mark as "Installed" — flips the primary CTA. */
  installed?: boolean;
}

interface AppCatalogCardProps extends HTMLAttributes<HTMLDivElement> {
  app: AppCatalogItem;
  onInstall?: (appId: string) => void;
  onOpen?: (appId: string) => void;
  /** Render-prop to override the default letter avatar. */
  renderIcon?: (app: AppCatalogItem) => ReactNode;
}

/**
 * Card for the FluxVale app catalog. Shows icon, name, category, short
 * description, license + stars, and a primary CTA that flips between
 * "Install" and "Open" when `installed` is true.
 */
export function AppCatalogCard({
  app,
  onInstall,
  onOpen,
  renderIcon,
  className,
  ...props
}: AppCatalogCardProps) {
  const initial = app.name.charAt(0).toUpperCase();
  const cta = app.installed ? "Open" : "Install";

  return (
    <article
      className={cn(
        "flex flex-col gap-3 rounded-lg border border-border bg-surface p-4",
        "transition-shadow hover:shadow-md",
        className
      )}
      {...props}
    >
      <div className="flex items-start gap-3">
        <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-md bg-primary-muted text-lg font-semibold text-primary">
          {renderIcon?.(app) ?? initial}
        </div>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2">
            <h3 className="truncate text-base font-semibold text-content">{app.name}</h3>
            {app.version && (
              <Badge variant="neutral" size="sm">
                v{app.version}
              </Badge>
            )}
          </div>
          <p className="text-xs uppercase tracking-wide text-content-muted">{app.category}</p>
        </div>
      </div>

      <p className="line-clamp-2 text-sm text-content-muted">{app.description}</p>

      <div className="flex items-center gap-3 text-xs text-content-muted">
        {app.license && (
          <Badge variant="outline" size="sm">
            {app.license}
          </Badge>
        )}
        {app.stars !== undefined && (
          <span className="inline-flex items-center gap-1 tabular-nums">
            <Star className="h-3 w-3 fill-current text-warning" aria-hidden="true" />
            {(app.stars / 1000).toFixed(1)}k
          </span>
        )}
      </div>

      <div className="mt-auto pt-1">
        {app.installed ? (
          <Button variant="secondary" size="sm" className="w-full" onClick={() => onOpen?.(app.id)}>
            {cta}
          </Button>
        ) : (
          <Button
            variant="primary"
            size="sm"
            className="w-full"
            onClick={() => onInstall?.(app.id)}
          >
            {cta}
          </Button>
        )}
      </div>
    </article>
  );
}
