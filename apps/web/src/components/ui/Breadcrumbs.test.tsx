import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Breadcrumbs } from "./Breadcrumbs";

describe("Breadcrumbs", () => {
  const items = [
    { label: "Pods", href: "/pods" },
    { label: "immich", href: "/pods/immich" },
    { label: "Settings" },
  ];

  it("renders links for non-final items and aria-current text for the last", () => {
    render(<Breadcrumbs items={items} />);
    const links = screen.getAllByRole("link");
    expect(links).toHaveLength(2);
    expect(links[0]).toHaveAttribute("href", "/pods");
    const current = screen.getByText("Settings");
    expect(current.closest("span")).toHaveAttribute("aria-current", "page");
  });

  it("renders separators between items", () => {
    const { container } = render(<Breadcrumbs items={items} />);
    // ChevronRight separators render as svgs (2 separators for 3 items)
    expect(container.querySelectorAll("svg")).toHaveLength(2);
  });

  it("uses a custom renderItem", () => {
    render(
      <Breadcrumbs
        items={items}
        renderItem={(item) => <button key={String(item.label)}>{item.label}</button>}
      />
    );
    expect(screen.getAllByRole("button")).toHaveLength(3);
  });
});
