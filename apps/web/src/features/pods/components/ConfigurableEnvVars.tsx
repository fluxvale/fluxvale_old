import { useEffect, useMemo } from "react";
import type { ConfigurableEnvVarSpec } from "@/api/configurable-env-vars";
import { Input } from "@/components/ui/Input";
import { Switch } from "@/components/ui/Switch";
import { InlineError } from "@/components/ui/InlineError";
import { cn } from "@/lib/utils";

interface ConfigurableEnvVarsProps {
  /** Schema describing the user-configurable env vars for the selected AppVersion. */
  schema: Record<string, ConfigurableEnvVarSpec>;
  /** The schema-keyed slice of the form's env_vars (field name -> value). */
  values: Record<string, string>;
  onChange: (values: Record<string, string>) => void;
  /** Notifies the parent when a required field is empty (blocks submit). */
  onErrorChange?: (hasError: boolean) => void;
  className?: string;
}

/** Mirrors the backend's "empty = missing" semantic for required fields. */
function isEmpty(value: string | undefined): boolean {
  return value === undefined || value === "";
}

export function ConfigurableEnvVars({
  schema,
  values,
  onChange,
  onErrorChange,
  className,
}: ConfigurableEnvVarsProps) {
  const entries = useMemo(() => Object.entries(schema), [schema]);

  const missingRequiredFields = useMemo(
    () =>
      entries
        .filter(([field, spec]) => spec.required === true && isEmpty(values[field]))
        .map(([field]) => field),
    [entries, values]
  );

  useEffect(() => {
    onErrorChange?.(missingRequiredFields.length > 0);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- onErrorChange is a stable callback
  }, [missingRequiredFields]);

  const update = (field: string, value: string) => {
    onChange({ ...values, [field]: value });
  };

  return (
    <div className={cn("space-y-4", className)}>
      {entries.map(([field, spec]) => (
        <ConfigurableField
          key={field}
          field={field}
          spec={spec}
          value={values[field] ?? ""}
          invalid={missingRequiredFields.includes(field)}
          onChange={(v) => update(field, v)}
        />
      ))}
    </div>
  );
}

interface ConfigurableFieldProps {
  field: string;
  spec: ConfigurableEnvVarSpec;
  value: string;
  invalid: boolean;
  onChange: (value: string) => void;
}

function ConfigurableField({ field, spec, value, invalid, onChange }: ConfigurableFieldProps) {
  const id = `cev-${field}`;
  const isRequired = spec.required === true;
  const labelId = `${id}-label`;
  const errorId = `${id}-error`;

  return (
    <div className="flex flex-col gap-1.5">
      <label id={labelId} htmlFor={id} className="text-sm font-medium text-content">
        {spec.label}
        {isRequired && (
          <span aria-hidden="true" className="text-danger">
            {" "}
            *
          </span>
        )}
      </label>

      {spec.type === "boolean" ? (
        <div className="flex items-center gap-2 py-1">
          <Switch
            id={id}
            aria-labelledby={labelId}
            aria-required={isRequired}
            aria-invalid={invalid || undefined}
            aria-describedby={invalid ? errorId : undefined}
            checked={value === "true"}
            onCheckedChange={(c) => onChange(String(c))}
          />
          <span className="text-sm text-content-muted" data-testid={`${id}-value`}>
            {value === "true" ? "On" : "Off"}
          </span>
        </div>
      ) : (
        <Input
          id={id}
          type={spec.secret === true ? "password" : spec.type === "integer" ? "number" : "text"}
          inputSize="sm"
          aria-required={isRequired}
          placeholder={spec.default ?? ""}
          value={value}
          onChange={(e) => onChange(e.target.value)}
          error={invalid ? `${spec.label} is required` : undefined}
        />
      )}

      {spec.description && <p className="text-xs text-content-muted">{spec.description}</p>}
      {invalid && spec.type === "boolean" && (
        <InlineError id={errorId}>{`${spec.label} is required`}</InlineError>
      )}
    </div>
  );
}
