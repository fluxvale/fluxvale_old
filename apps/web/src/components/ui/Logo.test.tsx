import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Logo } from "./Logo";

describe("Logo", () => {
  it("renders full variant with mark and wordmark", () => {
    render(<Logo />);
    expect(screen.getByText("FluxVale")).toBeInTheDocument();
    expect(screen.getByText("Flux")).toBeInTheDocument();
    expect(screen.getByText("Vale")).toBeInTheDocument();
  });

  it("renders mark-only variant without wordmark", () => {
    render(<Logo variant="mark" />);
    expect(screen.queryByText("Flux")).not.toBeInTheDocument();
    expect(screen.getByLabelText("FluxVale")).toBeInTheDocument();
  });

  it("renders tagline variant with tagline text", () => {
    render(<Logo variant="tagline" />);
    expect(screen.getByText("Effortless self-hosting for modern teams")).toBeInTheDocument();
  });

  it("applies size classes", () => {
    const { container: smContainer } = render(<Logo size="sm" />);
    const smMark = smContainer.querySelector("svg");
    expect(smMark?.getAttribute("class")).toContain("h-6");

    const { container: lgContainer } = render(<Logo size="lg" />);
    const lgMark = lgContainer.querySelector("svg");
    expect(lgMark?.getAttribute("class")).toContain("h-12");
  });

  it("applies custom className", () => {
    const { container } = render(<Logo className="custom-class" />);
    expect(container.querySelector(".custom-class")).toBeInTheDocument();
  });

  it("defaults to md size", () => {
    const { container } = render(<Logo />);
    const mark = container.querySelector("svg");
    expect(mark?.getAttribute("class")).toContain("h-8");
    expect(mark?.getAttribute("class")).toContain("w-8");
  });

  it("applies gradient clip classes to the Vale wordmark", () => {
    const { container } = render(<Logo />);
    const valeSpan = container.querySelector(".bg-clip-text");
    expect(valeSpan).toBeInTheDocument();
    expect(valeSpan?.getAttribute("class")).toContain("text-transparent");
    expect(valeSpan?.textContent).toBe("Vale");
  });

  it("mark variant includes a title element for tooltip fallback", () => {
    const { container } = render(<Logo variant="mark" />);
    const title = container.querySelector("svg title");
    expect(title).toHaveTextContent("FluxVale");
  });

  it("exposes FluxVale as the accessible name in full variant", () => {
    render(<Logo />);
    expect(screen.getByText("FluxVale")).toHaveClass("sr-only");
  });
});
