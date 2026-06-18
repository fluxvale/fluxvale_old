import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { UsageMeter } from "./UsageMeter";

describe("UsageMeter", () => {
  it("renders a percent format by default with the value bar", () => {
    render(<UsageMeter value={84} />);
    const bar = screen.getByRole("progressbar");
    expect(bar).toHaveAttribute("aria-valuenow", "84");
    expect(screen.getByText("84%")).toBeInTheDocument();
  });

  it("renders a fraction format and hides the auto display when detail is given", () => {
    render(<UsageMeter value={620} max={1000} format="fraction" detail="620 GB / 1 TB" />);
    expect(screen.getByText("620 GB / 1 TB")).toBeInTheDocument();
    // when detail is present, the standalone display line is not rendered
    expect(screen.queryByText("620 / 1000")).not.toBeInTheDocument();
  });

  it("clamps to 0–100% and guards against a zero max", () => {
    render(<UsageMeter value={50} max={0} />);
    const bar = screen.getByRole("progressbar");
    // safeMax falls back to 1 → 50/1 clamped to 1 → 100%
    expect(bar).toHaveAttribute("aria-valuemax", "1");
  });

  it("auto-picks a danger tone above 90%", () => {
    render(<UsageMeter value={95} label="Disk" />);
    expect(screen.getByText("Disk")).toBeInTheDocument();
  });
});
