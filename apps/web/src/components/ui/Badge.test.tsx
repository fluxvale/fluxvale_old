import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Badge } from "./Badge";

describe("Badge", () => {
  it("renders children with the default neutral variant", () => {
    render(<Badge>Running</Badge>);
    const badge = screen.getByText("Running");
    expect(badge.tagName).toBe("SPAN");
    expect(badge).toHaveClass("bg-surface-sunken");
  });

  it("renders a status dot when dot is set", () => {
    const { container } = render(
      <Badge variant="success" dot>
        Healthy
      </Badge>
    );
    const dot = container.querySelector("span > span[aria-hidden]");
    expect(dot).toBeInTheDocument();
    expect(dot).toHaveClass("bg-success");
  });

  it("applies the small size classes", () => {
    render(<Badge size="sm">S</Badge>);
    expect(screen.getByText("S")).toHaveClass("text-xs", "px-2");
  });

  it("applies the outline variant", () => {
    render(<Badge variant="outline">Outlined</Badge>);
    expect(screen.getByText("Outlined")).toHaveClass("border", "border-border");
  });
});
