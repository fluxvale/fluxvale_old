import { useState, useCallback, useEffect } from "react";
import { cn } from "@/lib/utils";

interface PodEnvVarEditorProps {
  value: Record<string, string>;
  onChange: (value: Record<string, string>) => void;
  error?: string;
}

interface EnvVarRow {
  id: string;
  key: string;
  value: string;
}

// Convert value prop to rows array
function valueToRows(value: Record<string, string>): EnvVarRow[] {
  const entries = Object.entries(value);
  if (entries.length === 0) {
    return [{ id: crypto.randomUUID(), key: "", value: "" }];
  }
  return entries.map(([key, val]) => ({
    id: crypto.randomUUID(),
    key,
    value: val,
  }));
}

export function PodEnvVarEditor({ value, onChange, error }: PodEnvVarEditorProps) {
  const [rows, setRows] = useState<EnvVarRow[]>(() => valueToRows(value));

  // Sync internal state when value prop changes (e.g., form reset)
  useEffect(() => {
    setRows(valueToRows(value));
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
      id: crypto.randomUUID(),
      key: "",
      value: "",
    };
    const newRows = [...rows, newRow];
    setRows(newRows);
  };

  const removeRow = (id: string) => {
    const newRows = rows.filter((row) => row.id !== id);
    if (newRows.length === 0) {
      newRows.push({ id: crypto.randomUUID(), key: "", value: "" });
    }
    setRows(newRows);
    updateParent(newRows);
  };

  const updateRow = (id: string, field: "key" | "value", newValue: string) => {
    const newRows = rows.map((row) => (row.id === id ? { ...row, [field]: newValue } : row));
    setRows(newRows);
    updateParent(newRows);
  };

  const duplicateKeys = rows
    .filter((row) => row.key.trim())
    .map((row) => row.key.trim())
    .filter((key, idx, arr) => arr.indexOf(key) !== idx);

  return (
    <div className="space-y-3">
      {rows.map((row) => (
        <div key={row.id} className="flex items-start gap-2">
          <div className="flex-1">
            <input
              type="text"
              placeholder="Key"
              value={row.key}
              onChange={(e) => updateRow(row.id, "key", e.target.value)}
              className={cn(
                "w-full px-3 py-2 border rounded-md text-sm",
                duplicateKeys.includes(row.key.trim())
                  ? "border-red-500 focus:border-red-500 focus:ring-red-500"
                  : "border-gray-300 focus:border-blue-500 focus:ring-blue-500"
              )}
            />
            {duplicateKeys.includes(row.key.trim()) && (
              <p className="text-xs text-red-600 mt-1">Duplicate key</p>
            )}
          </div>
          <div className="flex-1">
            <input
              type="text"
              placeholder="Value"
              value={row.value}
              onChange={(e) => updateRow(row.id, "value", e.target.value)}
              className="w-full px-3 py-2 border border-gray-300 rounded-md text-sm focus:border-blue-500 focus:ring-blue-500"
            />
          </div>
          <button
            type="button"
            onClick={() => removeRow(row.id)}
            className="px-3 py-2 text-red-600 hover:text-red-800 hover:bg-red-50 rounded-md transition-colors"
            aria-label="Remove environment variable"
          >
            ×
          </button>
        </div>
      ))}

      <button
        type="button"
        onClick={addRow}
        className="text-sm text-indigo-600 hover:text-indigo-800 font-medium"
      >
        + Add environment variable
      </button>

      {error && <p className="text-sm text-red-600">{error}</p>}
    </div>
  );
}
