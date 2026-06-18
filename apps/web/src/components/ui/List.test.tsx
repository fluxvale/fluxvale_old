import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { List, ListItem } from "./List";

describe("List", () => {
  it("renders a plain <ul> by default", () => {
    render(
      <List>
        <ListItem>One</ListItem>
      </List>
    );
    expect(document.querySelector("ul")).toBeInTheDocument();
    expect(document.querySelector("ol")).not.toBeInTheDocument();
  });

  it("renders an <ol> for the ordered variant", () => {
    render(
      <List variant="ordered">
        <ListItem>First</ListItem>
      </List>
    );
    expect(document.querySelector("ol")).toBeInTheDocument();
  });

  it("applies tight spacing", () => {
    render(<List spacing="tight" data-testid="l" />);
    expect(screen.getByTestId("l")).toHaveClass("gap-1");
  });

  it("renders a marker before item content when provided", () => {
    render(
      <List>
        <ListItem marker="→">Go</ListItem>
      </List>
    );
    expect(screen.getByText("→")).toBeInTheDocument();
    expect(screen.getByText("Go")).toBeInTheDocument();
  });
});
