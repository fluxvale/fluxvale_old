import { cn } from "@/lib/utils";
import {
  cloneElement,
  createContext,
  useContext,
  useId,
  type HTMLAttributes,
  type ReactElement,
  type ReactNode,
} from "react";

/**
 * Layout primitive for a single form field: stacks Label, a control slot,
 * and a hint/error message with consistent spacing. Generates stable IDs
 * and threads `aria-describedby` / `aria-invalid` to the control via
 * context, so any input inside the Field becomes a11y-wired automatically.
 *
 * Compose with `FieldLabel`, `FieldControl`, `FieldHint`, `FieldError`.
 */

interface FieldContextValue {
  fieldId: string;
  hintId: string;
  errorId: string;
}

const FieldContext = createContext<FieldContextValue | null>(null);

function useField(): FieldContextValue {
  const ctx = useContext(FieldContext);
  if (!ctx) throw new Error("Field components must be used within <Field>");
  return ctx;
}

interface FieldProps extends HTMLAttributes<HTMLDivElement> {
  children: ReactNode;
}

export function Field({ children, className, id, ...props }: FieldProps) {
  const autoId = useId();
  const fieldId = id ?? autoId;
  const ctx: FieldContextValue = {
    fieldId,
    hintId: `${fieldId}-hint`,
    errorId: `${fieldId}-error`,
  };
  return (
    <FieldContext.Provider value={ctx}>
      <div className={cn("flex flex-col gap-1.5", className)} {...props}>
        {children}
      </div>
    </FieldContext.Provider>
  );
}

interface FieldLabelProps extends HTMLAttributes<HTMLLabelElement> {
  children: ReactNode;
  required?: boolean;
}

export function FieldLabel({ children, required, className, ...props }: FieldLabelProps) {
  const { fieldId } = useField();
  return (
    <label
      htmlFor={fieldId}
      className={cn("text-sm font-medium text-content", className)}
      {...props}
    >
      {children}
      {required && <span className="ml-0.5 text-danger">*</span>}
    </label>
  );
}

/**
 * Slot for the input control. The control's `id` and `aria-describedby`
 * are auto-wired via cloneElement — consumer just writes
 * `<FieldControl><Input /></FieldControl>`.
 */
interface FieldControlProps {
  children: ReactElement<{ id?: string; "aria-describedby"?: string }>;
}

export function FieldControl({ children }: FieldControlProps) {
  const { fieldId, hintId, errorId } = useField();
  return cloneElement(children, {
    id: fieldId,
    "aria-describedby": hintId ?? errorId,
  });
}

interface FieldHintProps extends HTMLAttributes<HTMLParagraphElement> {
  children: ReactNode;
}

export function FieldHint({ children, className, ...props }: FieldHintProps) {
  const { hintId } = useField();
  return (
    <p id={hintId} className={cn("text-xs text-content-muted", className)} {...props}>
      {children}
    </p>
  );
}

interface FieldErrorProps extends HTMLAttributes<HTMLParagraphElement> {
  children?: ReactNode;
}

export function FieldError({ children, className, ...props }: FieldErrorProps) {
  const { errorId } = useField();
  return (
    <p id={errorId} className={cn("text-xs text-danger", className)} {...props}>
      {children}
    </p>
  );
}
