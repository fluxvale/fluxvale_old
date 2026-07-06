import { useState, useCallback, useEffect, useRef, useMemo } from "react";
import { Input } from "@/components/ui/Input";
import { Button } from "@/components/ui/Button";
import { InlineError } from "@/components/ui/InlineError";

// Shallow equality check for objects
function shallowEqual(a: Record<string, string>, b: Record<string, string>): boolean {
  const keysA = Object.keys(a);
  const keysB = Object.keys(b);
  if (keysA.length !== keysB.length) return false;
  return keysA.every((key) => a[key] === b[key]);
}

interface PodEnvVarEditorProps {
  value: Record<string, string>;
  onChange: (value: Record<string, string>) => void;
  onErrorChange?: (hasError: boolean) => void;
  error?: string;
  /** Keys claimed by another section (e.g. schema fields). Typing one here is an error. */
  reservedKeys?: string[];
}

interface EnvVarRow {
  id: string;
  key: string;
  value: string;
}

// Generate a fallback ID for non-secure contexts
function generateId(): string {
  if (typeof crypto !== "undefined" && crypto.randomUUID) {
    return crypto.randomUUID();
  }
  return `${Date.now()}-${Math.random().toString(36).substring(2, 11)}`;
}

// Convert value prop to rows array, reusing existing IDs where possible
function valueToRows(value: Record<string, string>, existingRows?: EnvVarRow[]): EnvVarRow[] {
  const entries = Object.entries(value);
  if (entries.length === 0) {
    // If we already have an empty row, reuse its ID
    const existingEmptyRow = existingRows?.find((r) => r.key === "" && r.value === "");
    return [existingEmptyRow ?? { id: generateId(), key: "", value: "" }];
  }

  return entries.map(([key, val]) => {
    // Try to find existing row with same key to preserve ID
    const existingRow = existingRows?.find((r) => r.key === key);
    return {
      id: existingRow?.id ?? generateId(),
      key,
      value: val,
    };
  });
}

export function PodEnvVarEditor({
  value,
  onChange,
  onErrorChange,
  error,
  reservedKeys = [],
}: PodEnvVarEditorProps) {
  const [rows, setRows] = useState<EnvVarRow[]>(() => valueToRows(value));
  const isInternalChangeRef = useRef(false);
  const prevValueRef = useRef(value);

  // Sync internal state when value prop changes from external sources (e.g., form reset)
  // Skip if the change originated from this component to avoid focus loss
  // Note: setState in effect is intentional here to sync external form state changes
  useEffect(() => {
    // Only sync if value changed from external source (not from our onChange)
    if (isInternalChangeRef.current) {
      isInternalChangeRef.current = false;
      prevValueRef.current = value;
      return;
    }

    // Only sync if value actually changed using shallow comparison (react-hook-form creates new objects)
    if (!shallowEqual(value, prevValueRef.current)) {
      setRows((currentRows) => valueToRows(value, currentRows));
      prevValueRef.current = value;
    }
  }, [value]);

  const updateParent = useCallback(
    (newRows: EnvVarRow[]) => {
      const newValue: Record<string, string> = {};
      newRows.forEach((row) => {
        if (row.key.trim()) {
          newValue[row.key.trim()] = row.value;
        }
      });
      onChange(newValue);
    },
    [onChange]
  );

  const addRow = () => {
    const newRow: EnvVarRow = {
      id: generateId(),
      key: "",
      value: "",
    };
    const newRows = [...rows, newRow];
    isInternalChangeRef.current = true;
    setRows(newRows);
    updateParent(newRows);
  };

  const removeRow = (id: string) => {
    const newRows = rows.filter((row) => row.id !== id);
    if (newRows.length === 0) {
      newRows.push({ id: generateId(), key: "", value: "" });
    }
    isInternalChangeRef.current = true;
    setRows(newRows);
    updateParent(newRows);
  };

  const updateRow = (id: string, field: "key" | "value", newValue: string) => {
    const newRows = rows.map((row) => (row.id === id ? { ...row, [field]: newValue } : row));
    isInternalChangeRef.current = true;
    setRows(newRows);
    updateParent(newRows);
  };

  const duplicateKeys = useMemo(
    () =>
      rows
        .filter((row) => row.key.trim())
        .map((row) => row.key.trim())
        .filter((key, idx, arr) => arr.indexOf(key) !== idx),
    [rows]
  );

  const reservedSet = useMemo(() => new Set(reservedKeys), [reservedKeys]);

  const hasReservedCollision = useMemo(
    () => rows.some((row) => row.key.trim() !== "" && reservedSet.has(row.key.trim())),
    [rows, reservedSet]
  );

  // Notify parent of validation errors
  useEffect(() => {
    onErrorChange?.(duplicateKeys.length > 0 || hasReservedCollision);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- onErrorChange is a callback that shouldn't trigger re-runs
  }, [duplicateKeys, hasReservedCollision]);

  return (
    <div className="space-y-3">
      {rows.map((row) => (
        <div key={row.id} className="flex items-start gap-2">
          <Input
            className="flex-1"
            inputSize="sm"
            placeholder="Key"
            value={row.key}
            onChange={(e) => updateRow(row.id, "key", e.target.value)}
            error={
              reservedSet.has(row.key.trim()) && row.key.trim() !== ""
                ? "Reserved key"
                : duplicateKeys.includes(row.key.trim())
                  ? "Duplicate key"
                  : undefined
            }
          />
          <Input
            className="flex-1"
            inputSize="sm"
            placeholder="Value"
            value={row.value}
            onChange={(e) => updateRow(row.id, "value", e.target.value)}
          />
          <Button
            type="button"
            variant="ghost"
            size="sm"
            aria-label="Remove environment variable"
            onClick={() => removeRow(row.id)}
            className="text-danger hover:text-danger-hover hover:bg-danger-muted"
          >
            ×
          </Button>
        </div>
      ))}

      <Button
        type="button"
        variant="ghost"
        size="sm"
        onClick={addRow}
        className="text-primary hover:text-primary-active"
      >
        + Add environment variable
      </Button>

      {error && <InlineError>{error}</InlineError>}
    </div>
  );
}
