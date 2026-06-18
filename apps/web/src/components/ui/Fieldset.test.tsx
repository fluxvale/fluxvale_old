import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Fieldset, FieldsetRow } from "./Fieldset";

describe("Fieldset", () => {
  it("renders a native fieldset with legend and children", () => {
    render(
      <Fieldset legend="Network">
        <input />
      </Fieldset>
    );
    expect(screen.getByText("Network").tagName).toBe("LEGEND");
    expect(screen.getByRole("group")).toBeInTheDocument();
    expect(screen.getByRole("textbox")).toBeInTheDocument();
  });

  it("renders an optional description", () => {
    render(
      <Fieldset legend="Net" description="Outer network access">
        x
      </Fieldset>
    );
    expect(screen.getByText("Outer network access")).toBeInTheDocument();
  });

  it("FieldsetRow lays out its children", () => {
    const { container } = render(
      <FieldsetRow>
        <span>a</span>
        <span>b</span>
      </FieldsetRow>
    );
    expect(container.querySelectorAll("span")).toHaveLength(2);
  });
});
