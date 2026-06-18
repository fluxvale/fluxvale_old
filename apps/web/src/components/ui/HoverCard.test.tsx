import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { HoverCard, HoverCardContent, HoverCardTrigger } from "./HoverCard";

describe("HoverCard", () => {
  it("renders its content when defaultOpen", () => {
    render(
      <HoverCard defaultOpen>
        <HoverCardTrigger asChild>
          <a href="#">@fluxvale</a>
        </HoverCardTrigger>
        <HoverCardContent>Org profile card</HoverCardContent>
      </HoverCard>
    );
    expect(screen.getByText("@fluxvale")).toBeInTheDocument();
    expect(screen.getByText("Org profile card")).toBeInTheDocument();
  });
});
