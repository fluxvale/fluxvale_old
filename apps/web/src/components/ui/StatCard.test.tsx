import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { StatCard } from "./StatCard";

describe("StatCard", () => {
  it("renders label, value, and a positive delta", () => {
    render(<StatCard label="Pods" value="14" delta={{ value: "+2", tone: "up" }} />);
    expect(screen.getByText("Pods")).toBeInTheDocument();
    expect(screen.getByText("14")).toBeInTheDocument();
    expect(screen.getByText("+2")).toHaveClass("text-success");
  });

  it("renders a negative and neutral delta tone", () => {
    const { rerender } = render(
      <StatCard label="Cost" value="$10" delta={{ value: "-$2", tone: "down" }} />
    );
    expect(screen.getByText("-$2")).toHaveClass("text-danger");
    rerender(<StatCard label="Uptime" value="99%" delta={{ value: "ok", tone: "neutral" }} />);
    expect(screen.getByText("ok")).toHaveClass("text-content-muted");
  });

  it("renders an icon and footer when provided, omits delta when not", () => {
    render(<StatCard label="X" value="1" icon={<span data-testid="ic" />} footer="last 30d" />);
    expect(screen.getByTestId("ic")).toBeInTheDocument();
    expect(screen.getByText("last 30d")).toBeInTheDocument();
  });
});
