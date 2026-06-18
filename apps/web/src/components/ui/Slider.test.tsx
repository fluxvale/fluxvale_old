import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Slider } from "./Slider";

describe("Slider", () => {
  it("renders a single thumb for a single value", () => {
    render(<Slider value={[40]} aria-label="mem" />);
    // Radix slider thumbs have role="slider"
    expect(screen.getAllByRole("slider")).toHaveLength(1);
  });

  it("renders two thumbs for a range value", () => {
    render(<Slider value={[25, 75]} aria-label="range" />);
    expect(screen.getAllByRole("slider")).toHaveLength(2);
  });

  it("defaults to a single thumb when no value/defaultValue is given", () => {
    render(<Slider aria-label="default" />);
    expect(screen.getAllByRole("slider")).toHaveLength(1);
  });
});
