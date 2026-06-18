import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

export interface NavItem {
  key: string;
  label: ReactNode;
  icon?: ReactNode;
  href?: string;
  active?: boolean;
  disabled?: boolean;
  badge?: ReactNode;
}

export interface NavGroup {
  label?: ReactNode;
  items: NavItem[];
}

interface SidebarProps extends HTMLAttributes<HTMLElement> {
  groups: NavGroup[];
  /** Custom item renderer — use to swap the default <a> for router Link. */
  renderItem?: (item: NavItem) => ReactNode;
  header?: ReactNode;
  footer?: ReactNode;
  /** Collapse the sidebar to an icon-only rail (width ~64px). */
  collapsed?: boolean;
}

/**
 * App-shell sidebar navigation. Renders semantic <nav> + grouped lists of
 * items. Pass `renderItem` to use your router's `<Link>` component; the
 * default renderer is a plain `<a>`. Header/footer slots are common spots
 * for org switcher and user menu.
 */
export function Sidebar({
  groups,
  renderItem,
  header,
  footer,
  collapsed = false,
  className,
  ...props
}: SidebarProps) {
  return (
    <aside
      className={cn(
        "flex h-full flex-col border-r border-border bg-surface",
        collapsed ? "w-16" : "w-60",
        className
      )}
      {...props}
    >
      {header && (
        <div className={cn("border-b border-border p-3", collapsed && "px-2")}>{header}</div>
      )}
      <nav aria-label="Sidebar" className={cn("flex-1 overflow-y-auto p-2", collapsed && "px-1")}>
        {groups.map((group, gi) => (
          <div key={gi} className="mb-4 last:mb-0">
            {group.label && !collapsed && (
              <div className="mb-1 px-2 text-xs font-semibold uppercase tracking-wide text-content-subtle">
                {group.label}
              </div>
            )}
            <ul className="flex flex-col gap-0.5">
              {group.items.map((item) => (
                <li key={item.key}>
                  {renderItem ? (
                    renderItem(item)
                  ) : (
                    <SidebarLink item={item} collapsed={collapsed} />
                  )}
                </li>
              ))}
            </ul>
          </div>
        ))}
      </nav>
      {footer && (
        <div className={cn("border-t border-border p-3", collapsed && "px-2")}>{footer}</div>
      )}
    </aside>
  );
}

interface SidebarLinkProps {
  item: NavItem;
  collapsed: boolean;
}

function SidebarLink({ item, collapsed }: SidebarLinkProps) {
  const Tag = item.disabled ? "span" : "a";
  return (
    <Tag
      {...(!item.disabled && item.href ? { href: item.href } : {})}
      aria-current={item.active ? "page" : undefined}
      aria-disabled={item.disabled ? true : undefined}
      title={collapsed ? String(item.label) : undefined}
      className={cn(
        "flex items-center gap-2.5 rounded-md px-2 py-1.5 text-sm transition-colors",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-surface",
        collapsed && "justify-center px-0",
        item.active
          ? "bg-primary-muted text-primary font-medium"
          : "text-content-muted hover:bg-surface-sunken hover:text-content",
        item.disabled && "pointer-events-none opacity-50"
      )}
    >
      {item.icon && (
        <span className="shrink-0 text-content-subtle" aria-hidden="true">
          {item.icon}
        </span>
      )}
      {!collapsed && (
        <>
          <span className="flex-1 truncate">{item.label}</span>
          {item.badge && <span className="shrink-0 text-xs">{item.badge}</span>}
        </>
      )}
    </Tag>
  );
}
