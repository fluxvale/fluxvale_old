import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Sidebar, type NavGroup } from "./Sidebar";

describe("Sidebar", () => {
  const groups: NavGroup[] = [
    {
      label: "Overview",
      items: [
        { key: "dash", label: "Dashboard", href: "#", active: true, badge: "3" },
        { key: "pods", label: "Pods", href: "#" },
        { key: "off", label: "Disabled", disabled: true },
      ],
    },
  ];

  it("renders links, marks the active item, and shows the badge", () => {
    render(<Sidebar groups={groups} />);
    expect(screen.getAllByRole("link")).toHaveLength(2);
    // aria-current sits on the outer <a>, not the inner label span
    expect(document.querySelector('[aria-current="page"]')).not.toBeNull();
    expect(screen.getByText("3")).toBeInTheDocument();
    // disabled item renders as a <span> with aria-disabled, not a link
    expect(screen.queryByRole("link", { name: /Disabled/ })).not.toBeInTheDocument();
    expect(screen.getByText("Disabled").closest("[aria-disabled]")).not.toBeNull();
  });

  it("hides labels and group headings when collapsed, adding a title", () => {
    render(<Sidebar groups={groups} collapsed />);
    const dash = screen.getByTitle("Dashboard");
    expect(dash).toBeInTheDocument();
    expect(screen.queryByText("Overview")).not.toBeInTheDocument();
  });

  it("renders header and footer slots", () => {
    render(
      <Sidebar groups={groups} header={<div>Org switcher</div>} footer={<div>User menu</div>} />
    );
    expect(screen.getByText("Org switcher")).toBeInTheDocument();
    expect(screen.getByText("User menu")).toBeInTheDocument();
  });

  it("uses a custom renderItem", () => {
    render(
      <Sidebar
        groups={groups}
        renderItem={(item) => <button key={item.key}>{item.label}</button>}
      />
    );
    expect(screen.getAllByRole("button").length).toBeGreaterThan(0);
  });
});
