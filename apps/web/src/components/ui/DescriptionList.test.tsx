import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { DescriptionList } from "./DescriptionList";

describe("DescriptionList", () => {
  const items = [
    { term: "Image", description: "immich:1.105" },
    { term: "Region", description: "us-east" },
  ];

  it("renders a <dl> with dt/dd pairs", () => {
    const { container } = render(<DescriptionList items={items} />);
    expect(container.querySelector("dl")).toBeInTheDocument();
    expect(screen.getByText("Image").tagName).toBe("DT");
    expect(screen.getByText("immich:1.105").tagName).toBe("DD");
    expect(screen.getAllByRole("term")).toHaveLength(2);
  });

  it("uses the narrow label width by default", () => {
    render(<DescriptionList items={items} />);
    expect(screen.getByText("Image")).toHaveClass("min-w-32");
  });

  it("switches to the wide label width", () => {
    render(<DescriptionList items={items} labelWidth="wide" />);
    expect(screen.getByText("Image")).toHaveClass("min-w-48");
  });
});
