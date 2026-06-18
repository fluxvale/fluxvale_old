import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { RadioGroup, RadioGroupItem, RadioOption } from "./RadioGroup";

describe("RadioGroup", () => {
  it("renders options and fires onValueChange on selection", async () => {
    const user = userEvent.setup();
    const onValueChange = vi.fn();
    render(
      <RadioGroup value="a" onValueChange={onValueChange}>
        <RadioOption value="a" label="Auto" description="Updates itself" />
        <RadioOption value="b" label="Manual" />
      </RadioGroup>
    );
    expect(screen.getByText("Auto")).toBeInTheDocument();
    expect(screen.getByText("Updates itself")).toBeInTheDocument();
    await user.click(screen.getByText("Manual"));
    expect(onValueChange).toHaveBeenCalledWith("b");
  });

  it("marks a disabled option", () => {
    render(
      <RadioGroup>
        <RadioOption value="x" label="Nope" disabled />
      </RadioGroup>
    );
    expect(screen.getByRole("radio")).toBeDisabled();
  });

  it("renders a standalone RadioGroupItem", () => {
    render(
      <RadioGroup>
        <RadioGroupItem value="s" aria-label="standalone" />
      </RadioGroup>
    );
    expect(screen.getByRole("radio")).toBeInTheDocument();
  });
});
