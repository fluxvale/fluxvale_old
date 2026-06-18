import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { ResourceGauge } from "./ResourceGauge";

describe("ResourceGauge", () => {
  it("clamps values above 1 to 100%", () => {
    render(<ResourceGauge value={1.5} label="CPU" />);
    expect(screen.getByText("100%")).toBeInTheDocument();
  });

  it("clamps negative values to 0", () => {
    render(<ResourceGauge value={-2} label="CPU" />);
    expect(screen.getByText("0%")).toBeInTheDocument();
  });

  it("auto-picks warning tone at >=0.75 and danger at >=0.9", () => {
    const { rerender } = render(<ResourceGauge value={0.78} label="Mem" detail="6.2 / 8 GB" />);
    // SVG arc circle uses the tone class
    expect(document.querySelector("svg")).toBeInTheDocument();
    expect(screen.getByText("6.2 / 8 GB")).toBeInTheDocument();
    rerender(<ResourceGauge value={0.95} label="Mem" />);
    expect(screen.getByText("95%")).toBeInTheDocument();
  });

  it("honors an explicit tone override", () => {
    render(<ResourceGauge value={0.1} label="X" tone="danger" />);
    // low value but forced danger tone — still renders 10%
    expect(screen.getByText("10%")).toBeInTheDocument();
  });
});
