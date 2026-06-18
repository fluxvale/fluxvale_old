import { cn } from "@/lib/utils";
import { forwardRef, useId, type TextareaHTMLAttributes } from "react";

export type TextareaSize = "sm" | "md" | "lg";

interface TextareaProps extends TextareaHTMLAttributes<HTMLTextAreaElement> {
  label?: string;
  hint?: string;
  error?: string;
  textareaSize?: TextareaSize;
}

const sizeClasses: Record<TextareaSize, string> = {
  sm: "min-h-16 px-2.5 py-1.5 text-sm",
  md: "min-h-20 px-3 py-2 text-sm",
  lg: "min-h-28 px-3.5 py-2.5 text-base",
};

/**
 * Multi-line text input. Mirrors `Input` semantics: forwards its ref for
 * react-hook-form `register()`, auto-generates label/hint/error wiring,
 * and shows error styling + `aria-invalid` when `error` is provided.
 */
export const Textarea = forwardRef<HTMLTextAreaElement, TextareaProps>(function Textarea(
  { label, hint, error, textareaSize = "md", className, id, rows, ...props },
  ref
) {
  const autoId = useId();
  const fieldId = id ?? autoId;
  const hintId = `${fieldId}-hint`;
  const errorId = `${fieldId}-error`;
  const describedBy = error ? errorId : hint ? hintId : undefined;

  return (
    <div className="flex flex-col gap-1.5">
      {label && (
        <label htmlFor={fieldId} className="text-sm font-medium text-content">
          {label}
        </label>
      )}
      <textarea
        ref={ref}
        id={fieldId}
        rows={rows ?? 4}
        aria-invalid={error ? true : undefined}
        aria-describedby={describedBy}
        className={cn(
          "w-full rounded-md border bg-surface text-content shadow-xs transition-colors",
          "placeholder:text-content-subtle",
          "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-surface",
          "resize-y disabled:cursor-not-allowed disabled:opacity-50",
          sizeClasses[textareaSize],
          error
            ? "border-danger focus-visible:ring-danger"
            : "border-border-strong focus-visible:border-primary",
          className
        )}
        {...props}
      />
      {error ? (
        <p id={errorId} className="text-xs text-danger">
          {error}
        </p>
      ) : hint ? (
        <p id={hintId} className="text-xs text-content-muted">
          {hint}
        </p>
      ) : null}
    </div>
  );
});
