import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Input } from "./Input";

describe("Input", () => {
  it("renders a label and text input", () => {
    render(<Input label="Email" />);
    expect(screen.getByLabelText("Email")).toBeInTheDocument();
  });

  it("shows a hint when provided", () => {
    render(<Input hint="We never share" />);
    expect(screen.getByText("We never share")).toBeInTheDocument();
  });

  it("shows the error and marks aria-invalid, hiding the hint", () => {
    render(<Input hint="h" error="Bad email" />);
    const input = screen.getByRole("textbox");
    expect(input).toHaveAttribute("aria-invalid", "true");
    expect(screen.getByText("Bad email")).toBeInTheDocument();
    expect(screen.queryByText("h")).not.toBeInTheDocument();
  });

  it("renders leading and trailing icons", () => {
    render(
      <Input leadingIcon={<span data-testid="li" />} trailingIcon={<span data-testid="ti" />} />
    );
    expect(screen.getByTestId("li")).toBeInTheDocument();
    expect(screen.getByTestId("ti")).toBeInTheDocument();
  });
});
