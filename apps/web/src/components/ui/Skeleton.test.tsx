import { describe, it, expect } from "vitest";
import { render } from "@testing-library/react";
import { Skeleton } from "./Skeleton";

describe("Skeleton", () => {
  it("is aria-hidden and pulses by default", () => {
    const { container } = render(<Skeleton />);
    const el = container.firstChild as HTMLElement;
    expect(el).toHaveAttribute("aria-hidden", "true");
    expect(el).toHaveClass("animate-pulse", "bg-surface-sunken");
  });

  it("disables the pulse animation when pulse={false}", () => {
    const { container } = render(<Skeleton pulse={false} />);
    expect(container.firstChild).not.toHaveClass("animate-pulse");
  });

  it("applies a sizing className", () => {
    const { container } = render(<Skeleton className="h-4 w-24 rounded" />);
    expect(container.firstChild).toHaveClass("h-4", "w-24");
  });
});
