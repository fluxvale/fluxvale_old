import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Field, FieldControl, FieldError, FieldHint, FieldLabel } from "./Field";
import { Input } from "./Input";

describe("Field", () => {
  it("wires label, control id, and aria-describedby to the hint", () => {
    render(
      <Field>
        <FieldLabel required>Pod name</FieldLabel>
        <FieldControl>
          <Input />
        </FieldControl>
        <FieldHint>Lowercase only</FieldHint>
      </Field>
    );
    const input = screen.getByRole("textbox");
    // FieldControl injects the field id onto the control
    expect(input.id).toBeTruthy();
    expect(input).toHaveAttribute("aria-describedby");
    expect(screen.getByText("*")).toBeInTheDocument();
  });

  it("renders a FieldError", () => {
    render(
      <Field>
        <FieldLabel>Name</FieldLabel>
        <FieldControl>
          <Input />
        </FieldControl>
        <FieldError>Required</FieldError>
      </Field>
    );
    expect(screen.getByText("Required")).toBeInTheDocument();
  });

  it("throws when a Field sub-component is used outside <Field>", () => {
    // Suppress the expected React error noise in the console.
    const spy = vi.spyOn(console, "error").mockImplementation(() => {});
    expect(() => render(<FieldLabel>orphan</FieldLabel>)).toThrow(/must be used within <Field>/);
    spy.mockRestore();
  });
});
