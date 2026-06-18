import type { HTMLAttributes, ReactNode } from "react";
import { cn } from "@/lib/utils";

interface PageHeaderProps extends Omit<HTMLAttributes<HTMLDivElement>, "title"> {
  title: string;
  description?: string;
  /** Right-aligned action area (buttons, menus, etc.). */
  actions?: ReactNode;
  /** Breadcrumb area rendered above the title (e.g. a `<Breadcrumbs>` tree). */
  breadcrumbs?: ReactNode;
}

export function PageHeader({
  title,
  description,
  actions,
  breadcrumbs,
  className,
  ...props
}: PageHeaderProps) {
  return (
    <div className={cn("flex flex-col gap-3", className)} {...props}>
      {breadcrumbs ? <div>{breadcrumbs}</div> : null}
      <div className="flex items-start justify-between gap-4">
        <div className="flex flex-col gap-1">
          <h1 className="text-2xl font-bold tracking-tight text-content sm:text-3xl">{title}</h1>
          {description ? <p className="text-content-muted">{description}</p> : null}
        </div>
        {actions ? <div className="flex shrink-0 items-center gap-2">{actions}</div> : null}
      </div>
    </div>
  );
}
