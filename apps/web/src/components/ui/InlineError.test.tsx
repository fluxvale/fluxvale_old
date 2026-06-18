import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { InlineError } from "./InlineError";

describe("InlineError", () => {
  it("renders the message with role=alert", () => {
    render(<InlineError>Something broke</InlineError>);
    const alert = screen.getByRole("alert");
    expect(alert).toHaveTextContent("Something broke");
    expect(alert.tagName).toBe("P");
  });

  it("shows the warning icon by default", () => {
    const { container } = render(<InlineError>err</InlineError>);
    expect(container.querySelector("svg")).toBeInTheDocument();
  });

  it("hides the icon when withIcon={false}", () => {
    const { container } = render(<InlineError withIcon={false}>err</InlineError>);
    expect(container.querySelector("svg")).not.toBeInTheDocument();
  });
});
