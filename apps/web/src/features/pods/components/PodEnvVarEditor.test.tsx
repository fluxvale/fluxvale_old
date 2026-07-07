import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { PodEnvVarEditor } from "./PodEnvVarEditor";

describe("PodEnvVarEditor", () => {
  const mockOnChange = vi.fn();

  it("renders with empty value", () => {
    render(<PodEnvVarEditor value={{}} onChange={mockOnChange} />);

    // Should have one empty row by default
    const keyInput = screen.getByPlaceholderText("Key");
    const valueInput = screen.getByPlaceholderText("Value");

    expect(keyInput).toBeInTheDocument();
    expect(valueInput).toBeInTheDocument();
  });

  it("renders with existing values", () => {
    render(
      <PodEnvVarEditor
        value={{ DATABASE_URL: "postgres://localhost", API_KEY: "secret123" }}
        onChange={mockOnChange}
      />
    );

    // Should render existing key-value pairs
    expect(screen.getByDisplayValue("DATABASE_URL")).toBeInTheDocument();
    expect(screen.getByDisplayValue("postgres://localhost")).toBeInTheDocument();
    expect(screen.getByDisplayValue("API_KEY")).toBeInTheDocument();
    expect(screen.getByDisplayValue("secret123")).toBeInTheDocument();
  });

  it("calls onChange when key is updated", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{}} onChange={mockOnChange} />);

    const keyInput = screen.getByPlaceholderText("Key");
    await user.type(keyInput, "NEW_KEY");

    // Should have called onChange with the new key
    expect(mockOnChange).toHaveBeenCalled();
    const lastCall = mockOnChange.mock.calls[mockOnChange.mock.calls.length - 1];
    expect(lastCall[0]).toHaveProperty("NEW_KEY");
  });

  it("calls onChange when value is updated", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{}} onChange={mockOnChange} />);

    const valueInput = screen.getByPlaceholderText("Value");
    await user.type(valueInput, "new_value");

    expect(mockOnChange).toHaveBeenCalled();
  });

  it("adds new row when add button is clicked", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{}} onChange={mockOnChange} />);

    const addButton = screen.getByText(/Add environment variable/i);
    await user.click(addButton);

    // Should now have two rows
    const keyInputs = screen.getAllByPlaceholderText("Key");
    expect(keyInputs).toHaveLength(2);
  });

  it("removes row when delete button is clicked", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{ KEY1: "value1", KEY2: "value2" }} onChange={mockOnChange} />);

    // Initially has 2 rows
    expect(screen.getAllByPlaceholderText("Key")).toHaveLength(2);

    // Click delete on first row
    const deleteButtons = screen.getAllByLabelText("Remove environment variable");
    await user.click(deleteButtons[0]);

    // onChange should be called without KEY1
    expect(mockOnChange).toHaveBeenCalledWith({ KEY2: "value2" });
  });

  it("shows error message when provided", () => {
    render(
      <PodEnvVarEditor value={{}} onChange={mockOnChange} error="Invalid environment variables" />
    );

    expect(screen.getByText("Invalid environment variables")).toBeInTheDocument();
  });

  it("removes all rows and adds empty one when last row is deleted", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{ SINGLE_KEY: "value" }} onChange={mockOnChange} />);

    const deleteButton = screen.getByLabelText("Remove environment variable");
    await user.click(deleteButton);

    // Should call onChange with empty object (last row gets empty key)
    expect(mockOnChange).toHaveBeenCalled();
  });

  it("validates duplicate keys", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{ KEY1: "value1", KEY2: "value2" }} onChange={mockOnChange} />);

    // Change second key to match first
    const keyInputs = screen.getAllByPlaceholderText("Key");
    await user.clear(keyInputs[1]);
    await user.type(keyInputs[1], "KEY1");

    // Should show duplicate key error (at least one instance)
    const duplicateErrors = screen.getAllByText("Duplicate key");
    expect(duplicateErrors.length).toBeGreaterThan(0);
  });

  it("ignores rows with empty keys in output", async () => {
    const user = userEvent.setup();
    render(<PodEnvVarEditor value={{}} onChange={mockOnChange} />);

    // Type a value but leave key empty
    const valueInput = screen.getByPlaceholderText("Value");
    await user.type(valueInput, "some_value");

    // onChange should not include empty keys
    const calls = mockOnChange.mock.calls;
    const lastCall = calls[calls.length - 1][0];
    expect(Object.keys(lastCall)).not.toContain("");
  });

  it("calls onErrorChange when duplicate keys are detected", async () => {
    const user = userEvent.setup();
    const mockOnErrorChange = vi.fn();

    render(
      <PodEnvVarEditor
        value={{ KEY1: "value1", KEY2: "value2" }}
        onChange={mockOnChange}
        onErrorChange={mockOnErrorChange}
      />
    );

    // Initially no duplicates
    expect(mockOnErrorChange).toHaveBeenLastCalledWith(false);

    // Change second key to match first
    const keyInputs = screen.getAllByPlaceholderText("Key");
    await user.clear(keyInputs[1]);
    await user.type(keyInputs[1], "KEY1");

    // Should report error when duplicate detected
    expect(mockOnErrorChange).toHaveBeenLastCalledWith(true);
  });

  it("calls onErrorChange with false when duplicates are resolved", async () => {
    const user = userEvent.setup();
    const mockOnErrorChange = vi.fn();

    render(
      <PodEnvVarEditor
        value={{ KEY1: "value1", KEY1: "value2" }}
        onChange={mockOnChange}
        onErrorChange={mockOnErrorChange}
      />
    );

    // Clear the first key to resolve the duplicate
    const keyInputs = screen.getAllByPlaceholderText("Key");
    await user.clear(keyInputs[0]);

    // Should report no error when duplicate is resolved
    expect(mockOnErrorChange).toHaveBeenLastCalledWith(false);
  });

  it("flags a reserved key and reports onErrorChange", async () => {
    const user = userEvent.setup();
    const mockOnErrorChange = vi.fn();

    render(
      <PodEnvVarEditor
        value={{}}
        onChange={mockOnChange}
        onErrorChange={mockOnErrorChange}
        reservedKeys={["SMTP_HOST"]}
      />
    );

    // Initially no error
    expect(mockOnErrorChange).toHaveBeenLastCalledWith(false);

    // Type a reserved key
    const keyInput = screen.getByPlaceholderText("Key");
    await user.type(keyInput, "SMTP_HOST");

    // Should show "Reserved key" error and report it
    expect(screen.getByText("Reserved key")).toBeInTheDocument();
    expect(mockOnErrorChange).toHaveBeenLastCalledWith(true);
  });

  it("clears onErrorChange when the reserved collision is resolved", async () => {
    const user = userEvent.setup();
    const mockOnErrorChange = vi.fn();

    render(
      <PodEnvVarEditor
        value={{}}
        onChange={mockOnChange}
        onErrorChange={mockOnErrorChange}
        reservedKeys={["SMTP_HOST"]}
      />
    );

    const keyInput = screen.getByPlaceholderText("Key");
    await user.type(keyInput, "SMTP_HOST");
    expect(mockOnErrorChange).toHaveBeenLastCalledWith(true);

    // Rename to a non-reserved key
    await user.clear(keyInput);
    await user.type(keyInput, "MY_VAR");

    expect(mockOnErrorChange).toHaveBeenLastCalledWith(false);
    expect(screen.queryByText("Reserved key")).not.toBeInTheDocument();
  });
});
