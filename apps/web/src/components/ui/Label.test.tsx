import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Label } from "./Label";

describe("Label", () => {
  it("renders its children", () => {
    render(<Label>Email</Label>);
    expect(screen.getByText("Email")).toBeInTheDocument();
    expect(screen.getByText("Email").tagName).toBe("LABEL");
  });

  it("associates with a control via htmlFor", () => {
    render(<Label htmlFor="email">Email</Label>);
    expect(screen.getByText("Email")).toHaveAttribute("for", "email");
  });

  it("merges custom className", () => {
    render(<Label className="text-red-500">Email</Label>);
    // tailwind-merge resolves text-color conflicts (last wins); just assert
    // the custom class is applied.
    expect(screen.getByText("Email")).toHaveClass("text-red-500");
  });
});
