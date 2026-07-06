import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { useState } from "react";
import { ConfigurableEnvVars } from "./ConfigurableEnvVars";
import type { ConfigurableEnvVarSpec } from "@/api/configurable-env-vars";

const schema: Record<string, ConfigurableEnvVarSpec> = {
  SMTP_HOST: {
    label: "SMTP Host",
    description: "SMTP server hostname",
    type: "string",
    required: true,
    default: "localhost",
  },
  SMTP_PORT: { label: "SMTP Port", type: "integer", required: false },
  ENABLE_METRICS: { label: "Enable Metrics", type: "boolean", required: false },
  API_KEY: { label: "API Key", type: "string", secret: true },
};

// Stateful wrapper so controlled inputs accumulate typed values (a bare vi.fn
// parent leaves the controlled value unchanged, snapping the input back).
function Stateful({
  schema,
  initial = {},
  onChange,
  onErrorChange,
}: {
  schema: Record<string, ConfigurableEnvVarSpec>;
  initial?: Record<string, string>;
  onChange?: (v: Record<string, string>) => void;
  onErrorChange?: (e: boolean) => void;
}) {
  const [values, setValues] = useState(initial);
  return (
    <ConfigurableEnvVars
      schema={schema}
      values={values}
      onChange={(v) => {
        setValues(v);
        onChange?.(v);
      }}
      onErrorChange={onErrorChange}
    />
  );
}

describe("ConfigurableEnvVars", () => {
  it("renders a field per schema entry (input + switch)", () => {
    render(<ConfigurableEnvVars schema={schema} values={{}} onChange={() => {}} />);
    expect(screen.getByLabelText(/SMTP Host/)).toBeInTheDocument();
    expect(screen.getByLabelText(/SMTP Port/)).toBeInTheDocument();
    expect(screen.getByLabelText(/API Key/)).toBeInTheDocument();
    expect(screen.getByRole("switch", { name: /Enable Metrics/i })).toBeInTheDocument();
  });

  it("renders a required marker on required fields", () => {
    render(
      <ConfigurableEnvVars
        schema={{ X: { label: "Required Field", type: "string", required: true } }}
        values={{}}
        onChange={() => {}}
      />
    );
    // The asterisk is a dedicated span alongside the label.
    expect(screen.getByText("*")).toBeInTheDocument();
    expect(screen.getByLabelText(/Required Field/)).toBeInTheDocument();
  });

  it("renders secret fields as password inputs", () => {
    render(<ConfigurableEnvVars schema={schema} values={{}} onChange={() => {}} />);
    expect((screen.getByLabelText(/API Key/) as HTMLInputElement).type).toBe("password");
  });

  it("renders integer fields as number inputs", () => {
    render(<ConfigurableEnvVars schema={schema} values={{}} onChange={() => {}} />);
    expect((screen.getByLabelText(/SMTP Port/) as HTMLInputElement).type).toBe("number");
  });

  it("renders booleans as a switch storing true/false strings", async () => {
    const onChange = vi.fn();
    render(<Stateful schema={schema} onChange={onChange} />);
    const sw = screen.getByRole("switch", { name: /Enable Metrics/i });
    expect(sw).toHaveAttribute("aria-checked", "false");
    await userEvent.click(sw);
    expect(onChange).toHaveBeenLastCalledWith(expect.objectContaining({ ENABLE_METRICS: "true" }));
  });

  it("propagates accumulated string value changes", async () => {
    const onChange = vi.fn();
    render(<Stateful schema={schema} onChange={onChange} />);
    await userEvent.type(screen.getByLabelText(/SMTP Host/), "smtp.example.com");
    expect(onChange).toHaveBeenLastCalledWith(
      expect.objectContaining({ SMTP_HOST: "smtp.example.com" })
    );
  });

  it("reports an error when a required field is empty", () => {
    const onErrorChange = vi.fn();
    render(
      <ConfigurableEnvVars
        schema={schema}
        values={{ SMTP_HOST: "" }}
        onChange={() => {}}
        onErrorChange={onErrorChange}
      />
    );
    expect(onErrorChange).toHaveBeenLastCalledWith(true);
    expect(screen.getByText("SMTP Host is required")).toBeInTheDocument();
  });

  it("does not report an error when required fields are satisfied", () => {
    const onErrorChange = vi.fn();
    render(
      <ConfigurableEnvVars
        schema={schema}
        values={{ SMTP_HOST: "smtp.example.com" }}
        onChange={() => {}}
        onErrorChange={onErrorChange}
      />
    );
    expect(onErrorChange).toHaveBeenLastCalledWith(false);
  });

  it("reports a required error for an untouched boolean field", () => {
    const onErrorChange = vi.fn();
    render(
      <ConfigurableEnvVars
        schema={{ REQUIRED_FLAG: { label: "Required Flag", type: "boolean", required: true } }}
        values={{}}
        onChange={() => {}}
        onErrorChange={onErrorChange}
      />
    );
    expect(onErrorChange).toHaveBeenLastCalledWith(true);
    expect(screen.getByText("Required Flag is required")).toBeInTheDocument();
  });
});
