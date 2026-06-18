import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Alert } from "./Alert";

describe("Alert", () => {
  it("renders with the default info variant, title and body", () => {
    render(
      <Alert title="Heads up" icon={<span data-testid="i" />}>
        Be careful
      </Alert>
    );
    const alert = screen.getByRole("alert");
    expect(alert).toHaveTextContent("Heads up");
    expect(alert).toHaveTextContent("Be careful");
    expect(screen.getByTestId("i")).toBeInTheDocument();
  });

  it("applies danger-variant styling", () => {
    render(<Alert variant="danger" title="Boom" />);
    expect(screen.getByRole("alert")).toHaveClass("bg-danger/10");
    expect(screen.getByText("Boom")).toHaveClass("text-danger");
  });

  it("omits the icon and title when not provided", () => {
    render(<Alert>Body only</Alert>);
    expect(screen.getByRole("alert")).toHaveTextContent("Body only");
    expect(screen.queryByTestId("i")).not.toBeInTheDocument();
  });
});
