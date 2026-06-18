import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { CodeBlock } from "./CodeBlock";

// Hoisted mock. We override only `clipboard` while proxying every other
// property of the real navigator — `userEvent.setup()` reads navigator
// internals (userAgent, etc.) at setup time, so a bare `{ clipboard }` stub
// breaks it. Asserting against the captured `writeText` guarantees a real mock.
const writeText = vi.fn().mockResolvedValue(undefined);

describe("CodeBlock", () => {
  beforeEach(() => {
    writeText.mockClear();
    const real = navigator;
    vi.stubGlobal(
      "navigator",
      new Proxy(real, {
        get(target, prop, receiver) {
          if (prop === "clipboard") return { writeText };
          return Reflect.get(target, prop, receiver);
        },
      })
    );
  });
  afterEach(() => vi.unstubAllGlobals());

  it("renders the code body", () => {
    render(<CodeBlock code={'console.log("hi")'} copyable={false} />);
    expect(screen.getByText('console.log("hi")')).toBeInTheDocument();
  });

  it("shows a filename header, or the language when no filename", () => {
    // filename present (copyable off) → header renders with the filename
    const { rerender } = render(<CodeBlock code="x" filename="app.ts" copyable={false} />);
    expect(screen.getByText("app.ts")).toBeInTheDocument();
    // no filename, copyable on → header still renders, showing the language
    // (`uppercase` is a CSS class, so the DOM text stays lowercase).
    rerender(<CodeBlock code="x" language="bash" />);
    expect(screen.getByText("bash")).toBeInTheDocument();
  });

  it("copies code to the clipboard when the button is clicked", async () => {
    const user = userEvent.setup();
    render(<CodeBlock code="hello" />);
    await user.click(screen.getByRole("button", { name: "Copy code" }));
    expect(writeText).toHaveBeenCalledWith("hello");
  });

  it("renders a line-number gutter when showLineNumbers is set", () => {
    render(<CodeBlock code={"a\nb"} showLineNumbers copyable={false} />);
    expect(screen.getByText("1")).toBeInTheDocument();
    expect(screen.getByText("2")).toBeInTheDocument();
  });

  it("renders children instead of a raw <pre> when provided", () => {
    render(
      <CodeBlock code="ignored">
        <span data-testid="custom">highlighted</span>
      </CodeBlock>
    );
    expect(screen.getByTestId("custom")).toBeInTheDocument();
    expect(screen.queryByText("ignored")).not.toBeInTheDocument();
  });
});
