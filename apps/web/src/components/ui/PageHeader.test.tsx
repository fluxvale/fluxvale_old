import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { PageHeader } from "./PageHeader";

describe("PageHeader", () => {
  it("renders the title as a level-1 heading", () => {
    render(<PageHeader title="Pods" />);
    const heading = screen.getByRole("heading", { level: 1, name: "Pods" });
    expect(heading).toBeInTheDocument();
  });

  it("renders the description when provided", () => {
    render(<PageHeader title="Pods" description="Manage your containers." />);
    expect(screen.getByText("Manage your containers.")).toBeInTheDocument();
  });

  it("does not render a description when absent", () => {
    const { container } = render(<PageHeader title="Pods" />);
    expect(container.querySelector("p")).not.toBeInTheDocument();
  });

  it("renders the actions slot", () => {
    render(<PageHeader title="Dashboard" actions={<button>New Pod</button>} />);
    expect(screen.getByRole("button", { name: "New Pod" })).toBeInTheDocument();
  });

  it("renders the breadcrumbs slot above the title", () => {
    const { container } = render(
      <PageHeader title="my-app" breadcrumbs={<nav data-testid="bc">Pods / my-app</nav>} />
    );
    const breadcrumbs = screen.getByTestId("bc");
    const title = screen.getByRole("heading", { name: "my-app" });
    // breadcrumbs precede the title row in the DOM
    expect(breadcrumbs.compareDocumentPosition(title)).toBe(Node.DOCUMENT_POSITION_FOLLOWING);
    expect(container).toContainElement(breadcrumbs);
  });

  it("omits the actions and breadcrumbs containers when not provided", () => {
    render(<PageHeader title="Pods" />);
    expect(screen.queryByRole("navigation")).not.toBeInTheDocument();
    expect(screen.queryByRole("button")).not.toBeInTheDocument();
  });
});
