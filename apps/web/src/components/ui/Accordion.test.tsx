import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "./Accordion";

describe("Accordion", () => {
  it("toggles a single item open/closed", async () => {
    const user = userEvent.setup();
    render(
      <Accordion type="single">
        <AccordionItem value="a">
          <AccordionTrigger>Section A</AccordionTrigger>
          <AccordionContent>Content A</AccordionContent>
        </AccordionItem>
      </Accordion>
    );

    expect(screen.queryByText("Content A")).not.toBeInTheDocument();
    await user.click(screen.getByText("Section A"));
    expect(screen.getByText("Content A")).toBeInTheDocument();
  });
});
