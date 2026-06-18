import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { EmptyState } from "./EmptyState";

describe("EmptyState", () => {
  it("renders the title and an optional action", () => {
    render(
      <EmptyState title="No pods" action={<button>Create</button>}>
        ignored children
      </EmptyState>
    );
    expect(screen.getByRole("heading", { name: "No pods" })).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Create" })).toBeInTheDocument();
  });

  it("renders icon and description when provided", () => {
    render(
      <EmptyState title="Empty" description="Nothing here" icon={<span data-testid="ic" />} />
    );
    expect(screen.getByTestId("ic")).toBeInTheDocument();
    expect(screen.getByText("Nothing here")).toBeInTheDocument();
  });

  it("omits icon and description when not provided", () => {
    const { container } = render(<EmptyState title="Empty" />);
    expect(container.querySelector("svg")).not.toBeInTheDocument();
    expect(screen.queryByText("Nothing here")).not.toBeInTheDocument();
  });
});
