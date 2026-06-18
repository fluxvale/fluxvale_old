import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Checkbox } from "./Checkbox";

describe("Checkbox", () => {
  it("renders as a checkbox role", () => {
    render(<Checkbox aria-label="Agree" />);
    expect(screen.getByRole("checkbox")).toBeInTheDocument();
  });

  it("toggles to checked and fires onCheckedChange", async () => {
    const user = userEvent.setup();
    const onCheckedChange = vi.fn();
    render(<Checkbox checked={false} onCheckedChange={onCheckedChange} aria-label="c" />);
    await user.click(screen.getByRole("checkbox"));
    expect(onCheckedChange).toHaveBeenCalledWith(true);
  });

  it("renders the indeterminate state with a minus icon", () => {
    const { container } = render(
      <Checkbox checked="indeterminate" onCheckedChange={() => {}} aria-label="ind" />
    );
    expect(screen.getByRole("checkbox")).toHaveAttribute("data-state", "indeterminate");
    // lucide renders an <svg>; indeterminate shows Minus
    expect(container.querySelector("svg")).toBeInTheDocument();
  });
});
