import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Tip, Tooltip, TooltipContent, TooltipProvider, TooltipTrigger } from "./Tooltip";

describe("Tooltip", () => {
  it("shows content when defaultOpen", () => {
    render(
      <TooltipProvider>
        <Tooltip defaultOpen>
          <TooltipTrigger asChild>
            <button>hover me</button>
          </TooltipTrigger>
          <TooltipContent>Helpful tip</TooltipContent>
        </Tooltip>
      </TooltipProvider>
    );
    expect(screen.getByRole("tooltip")).toHaveTextContent("Helpful tip");
  });

  it("Tip convenience wrapper renders the trigger", () => {
    render(
      <TooltipProvider>
        <Tip content="hi">
          <button>trigger</button>
        </Tip>
      </TooltipProvider>
    );
    expect(screen.getByText("trigger")).toBeInTheDocument();
  });

  it("reveals the Tip content on hover", async () => {
    const user = userEvent.setup();
    render(
      <TooltipProvider delayDuration={0}>
        <Tip content="hovered">
          <button>t</button>
        </Tip>
      </TooltipProvider>
    );
    await user.hover(screen.getByText("t"));
    expect(await screen.findByRole("tooltip")).toHaveTextContent("hovered");
  });
});
