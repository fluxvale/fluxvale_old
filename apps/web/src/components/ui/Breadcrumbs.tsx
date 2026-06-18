import { cn } from "@/lib/utils";
import { ChevronRight } from "lucide-react";
import type { HTMLAttributes, ReactNode } from "react";

export interface BreadcrumbItem {
  label: ReactNode;
  /** Render-prop for custom link components (e.g. react-router's `<Link>`). */
  href?: string;
  icon?: ReactNode;
}

interface BreadcrumbsProps extends HTMLAttributes<HTMLElement> {
  items: BreadcrumbItem[];
  /** Custom renderer per item, e.g. to use react-router's `<Link>`. */
  renderItem?: (item: BreadcrumbItem, isLast: boolean) => ReactNode;
}

/**
 * Breadcrumb navigation trail. The last item is rendered as plain text
 * (no link), per ARIA pattern. Provide a `renderItem` to swap the default
 * `<a>` for your router's `<Link>` component.
 */
export function Breadcrumbs({ items, renderItem, className, ...props }: BreadcrumbsProps) {
  return (
    <nav aria-label="Breadcrumb" className={cn("flex", className)} {...props}>
      <ol className="flex flex-wrap items-center gap-1 text-sm">
        {items.map((item, i) => {
          const isLast = i === items.length - 1;
          return (
            <li key={i} className="flex items-center gap-1">
              {renderItem ? (
                renderItem(item, isLast)
              ) : isLast ? (
                <span
                  aria-current="page"
                  className="flex items-center gap-1 font-medium text-content"
                >
                  {item.icon}
                  {item.label}
                </span>
              ) : (
                <a
                  href={item.href}
                  className="flex items-center gap-1 text-content-muted hover:text-content"
                >
                  {item.icon}
                  {item.label}
                </a>
              )}
              {!isLast && (
                <ChevronRight
                  className="h-3.5 w-3.5 shrink-0 text-content-subtle"
                  aria-hidden="true"
                />
              )}
            </li>
          );
        })}
      </ol>
    </nav>
  );
}
