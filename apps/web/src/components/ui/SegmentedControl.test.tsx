import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { SegmentedControl, SegmentedControlItem } from "./SegmentedControl";

describe("SegmentedControl", () => {
  it("renders its items", () => {
    render(
      <SegmentedControl defaultValue="m">
        <SegmentedControlItem value="m">Monthly</SegmentedControlItem>
        <SegmentedControlItem value="y">Yearly</SegmentedControlItem>
      </SegmentedControl>
    );
    expect(screen.getByText("Monthly")).toBeInTheDocument();
    expect(screen.getByText("Yearly")).toBeInTheDocument();
  });

  it("calls onValueChange when an item is clicked", async () => {
    const user = userEvent.setup();
    const onValueChange = vi.fn();
    render(
      <SegmentedControl value="m" onValueChange={onValueChange}>
        <SegmentedControlItem value="m">Monthly</SegmentedControlItem>
        <SegmentedControlItem value="y">Yearly</SegmentedControlItem>
      </SegmentedControl>
    );
    await user.click(screen.getByText("Yearly"));
    expect(onValueChange).toHaveBeenCalledWith("y");
  });
});
