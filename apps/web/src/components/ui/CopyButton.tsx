import { cn } from "@/lib/utils";
import { Check, Copy } from "lucide-react";
import { useState, type ReactNode } from "react";

export type CopyButtonSize = "sm" | "md";

interface CopyButtonProps {
  /** The value to copy to the clipboard. */
  value: string;
  /** Accessible label describing what is being copied (e.g. "domain name"). */
  label?: string;
  /** Render the text label next to the icon. Default: true (icon-only when false). */
  showLabel?: boolean;
  /** Override the idle label text. Default: "Copy". */
  copyLabel?: ReactNode;
  /** Override the copied-confirmation text. Default: "Copied". */
  copiedLabel?: ReactNode;
  /** Button size. Default: "md". */
  size?: CopyButtonSize;
  className?: string;
  disabled?: boolean;
}

/**
 * Copy-to-clipboard button with a 1.5s "Copied" confirmation. Renders an
 * icon by default; pass `showLabel` to show a text label alongside it.
 *
 * Extracted from `CopyField` so it can be reused inline (e.g. in table cells)
 * without the surrounding labeled-field chrome.
 */
export function CopyButton({
  value,
  label = "value",
  showLabel = true,
  copyLabel = "Copy",
  copiedLabel = "Copied",
  size = "md",
  className,
  disabled = false,
}: CopyButtonProps) {
  const [copied, setCopied] = useState(false);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(value);
      setCopied(true);
      setTimeout(() => setCopied(false), 1500);
    } catch {
      // Clipboard unavailable (e.g. insecure context) — ensure no stuck state.
      setCopied(false);
    }
  };

  const iconClass = size === "sm" ? "h-3.5 w-3.5" : "h-4 w-4";
  const textClass = size === "sm" ? "text-xs" : "text-sm";

  return (
    <button
      type="button"
      onClick={handleCopy}
      disabled={disabled}
      className={cn(
        "inline-flex items-center gap-1.5 font-medium transition-colors",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset",
        "disabled:cursor-not-allowed disabled:opacity-50",
        textClass,
        copied ? "text-success" : "text-content-muted hover:text-content",
        className
      )}
      aria-label={`Copy ${label}`}
    >
      {copied ? (
        <Check className={iconClass} aria-hidden="true" />
      ) : (
        <Copy className={iconClass} aria-hidden="true" />
      )}
      {showLabel && (copied ? copiedLabel : copyLabel)}
    </button>
  );
}
