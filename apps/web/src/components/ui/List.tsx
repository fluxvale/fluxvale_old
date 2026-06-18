import { cn } from "@/lib/utils";
import type { HTMLAttributes, ReactNode } from "react";

export type ListVariant = "ordered" | "unordered" | "plain";

interface ListProps extends HTMLAttributes<HTMLUListElement> {
  variant?: ListVariant;
  /** "default" — each item gets bottom padding; "tight" — minimal gap. */
  spacing?: "default" | "tight";
}

const listStyles: Record<ListVariant, string> = {
  ordered: "",
  unordered: "",
  plain: "list-none",
};

/**
 * Semantically correct list with consistent item spacing. For ordered
 * lists, the `<ol>` element is rendered via the `as` prop — see example.
 *
 * The actual `<li>` items come from children.
 */
export function List({
  variant = "plain",
  spacing = "default",
  className,
  children,
  ...props
}: ListProps) {
  const Tag: "ul" | "ol" = variant === "ordered" ? "ol" : "ul";
  return (
    <Tag
      className={cn(
        "flex flex-col",
        spacing === "default" ? "gap-3" : "gap-1",
        listStyles[variant],
        className
      )}
      {...props}
    >
      {children}
    </Tag>
  );
}

interface ListItemProps extends HTMLAttributes<HTMLLIElement> {
  /** Optional marker/icon slot rendered before the content. */
  marker?: ReactNode;
}

export function ListItem({ marker, className, children, ...props }: ListItemProps) {
  return (
    <li
      className={cn(
        "flex items-start gap-2 text-sm text-content",
        marker && "list-none",
        className
      )}
      {...props}
    >
      {marker && <span className="mt-0.5 shrink-0 text-content-subtle">{marker}</span>}
      <span className="flex-1">{children}</span>
    </li>
  );
}
