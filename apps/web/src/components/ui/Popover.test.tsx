import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Popover, PopoverContent, PopoverTrigger } from "./Popover";

describe("Popover", () => {
  it("renders open content and closes via onOpenChange", async () => {
    const user = userEvent.setup();
    const onOpenChange = vi.fn();
    render(
      <Popover defaultOpen onOpenChange={onOpenChange}>
        <PopoverTrigger>Open</PopoverTrigger>
        <PopoverContent>Settings panel</PopoverContent>
      </Popover>
    );
    expect(screen.getByText("Settings panel")).toBeInTheDocument();
    await user.click(screen.getByText("Open"));
    expect(onOpenChange).toHaveBeenCalled();
  });
});
