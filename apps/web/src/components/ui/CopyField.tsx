import { cn } from "@/lib/utils";
import { useId, useState, type HTMLAttributes, type ReactNode } from "react";
import { CopyButton } from "./CopyButton";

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
  const [revealed, setRevealed] = useState(false);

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
        <CopyButton
          value={value}
          label={label ? String(label) : "value"}
          copiedLabel={copiedLabel}
          copyLabel={copyLabel}
          size="sm"
          className="border-l border-border px-3 hover:bg-surface"
        />
      </div>
      {hint && <p className="text-xs text-content-muted">{hint}</p>}
    </div>
  );
}
