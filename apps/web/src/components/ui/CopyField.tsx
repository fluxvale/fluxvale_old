import { cn } from "@/lib/utils";
import { Check, Copy } from "lucide-react";
import { useId, useState, type HTMLAttributes, type ReactNode } from "react";

interface CopyFieldProps extends Omit<HTMLAttributes<HTMLDivElement>, "children"> {
  /** The value to display and copy. */
  value: string;
  /** Optional label shown above the field. */
  label?: ReactNode;
  /** Optional helper text shown below the field. */
  hint?: ReactNode;
  /** Hide the value with the given mask char. Useful for API keys. */
  mask?: boolean;
  /** Truncate long values with ellipsis. Default: true. */
  truncate?: boolean;
  /** Override the copied-confirmation text. */
  copiedLabel?: ReactNode;
  /** Override the copy button text. */
  copyLabel?: ReactNode;
  /** Hide the visible value entirely (just shows a "reveal" toggle). */
  monospace?: boolean;
}

/**
 * Read-only field with a copy-to-clipboard action. Designed for API keys,
 * pod URLs, connection strings, and similar. Use the `mask` prop for
 * secret values.
 */
export function CopyField({
  value,
  label,
  hint,
  mask = false,
  truncate = true,
  copiedLabel = "Copied",
  copyLabel = "Copy",
  monospace = true,
  className,
  ...props
}: CopyFieldProps) {
  const fieldId = useId();
  const [copied, setCopied] = useState(false);
  const [revealed, setRevealed] = useState(false);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(value);
      setCopied(true);
      setTimeout(() => setCopied(false), 1500);
    } catch {
      // ignore
    }
  };

  const display = mask && !revealed ? "•".repeat(Math.min(value.length, 32)) : value;

  return (
    <div className={cn("flex flex-col gap-1.5", className)} {...props}>
      {label && (
        <label htmlFor={fieldId} className="text-sm font-medium text-content">
          {label}
        </label>
      )}
      <div className="flex items-stretch rounded-md border border-border-strong bg-surface-sunken">
        <code
          id={fieldId}
          className={cn(
            "flex-1 self-center px-3 py-2 text-sm text-content",
            monospace && "font-mono",
            truncate && "truncate"
          )}
          title={truncate ? value : undefined}
        >
          {display}
        </code>
        {mask && (
          <button
            type="button"
            onClick={() => setRevealed((r) => !r)}
            className="border-l border-border px-2.5 text-xs text-content-muted transition-colors hover:bg-surface hover:text-content focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset"
            aria-pressed={revealed}
          >
            {revealed ? "Hide" : "Reveal"}
          </button>
        )}
        <button
          type="button"
          onClick={handleCopy}
          className={cn(
            "inline-flex items-center gap-1.5 border-l border-border px-3 text-xs font-medium transition-colors",
            "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset",
            copied ? "text-success" : "text-content-muted hover:bg-surface hover:text-content"
          )}
          aria-label={`Copy ${label ? String(label) : "value"}`}
        >
          {copied ? (
            <>
              <Check className="h-3.5 w-3.5" aria-hidden="true" />
              {copiedLabel}
            </>
          ) : (
            <>
              <Copy className="h-3.5 w-3.5" aria-hidden="true" />
              {copyLabel}
            </>
          )}
        </button>
      </div>
      {hint && <p className="text-xs text-content-muted">{hint}</p>}
    </div>
  );
}
