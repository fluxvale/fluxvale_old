import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { CopyButton } from "./CopyButton";

// Proxy the real navigator so userEvent.setup() keeps its userAgent, while
// clipboard.writeText is a spy. Same trick as CopyField/CodeBlock tests.
const writeText = vi.fn().mockResolvedValue(undefined);

describe("CopyButton", () => {
  beforeEach(() => {
    writeText.mockClear();
    const real = navigator;
    vi.stubGlobal(
      "navigator",
      new Proxy(real, {
        get(t, p, r) {
          if (p === "clipboard") return { writeText };
          return Reflect.get(t, p, r);
        },
      })
    );
  });
  afterEach(() => vi.unstubAllGlobals());

  it("copies the value to the clipboard", async () => {
    const user = userEvent.setup();
    render(<CopyButton value="copyme" label="token" />);
    await user.click(screen.getByRole("button", { name: "Copy token" }));
    expect(writeText).toHaveBeenCalledWith("copyme");
  });

  it("shows the copy label by default", () => {
    render(<CopyButton value="x" label="URL" />);
    expect(screen.getByRole("button", { name: "Copy URL" })).toBeInTheDocument();
    expect(screen.getByText("Copy")).toBeInTheDocument();
  });

  it("renders icon-only when showLabel is false", () => {
    render(<CopyButton value="x" label="domain" showLabel={false} />);
    const button = screen.getByRole("button", { name: "Copy domain" });
    expect(button).toBeInTheDocument();
    expect(screen.queryByText("Copy")).not.toBeInTheDocument();
  });

  it("accepts custom copy and copied labels", () => {
    render(<CopyButton value="x" label="key" copyLabel="Copy key" copiedLabel="Key copied!" />);
    expect(screen.getByText("Copy key")).toBeInTheDocument();
  });

  it("clears the copied confirmation after a delay", async () => {
    const user = userEvent.setup();
    render(<CopyButton value="x" label="key" />);
    await user.click(screen.getByRole("button", { name: "Copy key" }));
    expect(screen.getByText("Copied")).toBeInTheDocument();

    // The 1500ms reset timer fires and reverts to the idle label.
    await new Promise((resolve) => setTimeout(resolve, 1600));
    expect(screen.getByText("Copy")).toBeInTheDocument();
  });

  it("is disabled when the disabled prop is set", () => {
    render(<CopyButton value="x" label="key" disabled />);
    expect(screen.getByRole("button", { name: "Copy key" })).toBeDisabled();
  });

  it("does not throw when the clipboard is unavailable", async () => {
    writeText.mockRejectedValueOnce(new Error("clipboard denied"));
    const user = userEvent.setup();
    render(<CopyButton value="x" label="key" />);
    // Should reject internally without surfacing an unhandled rejection.
    await user.click(screen.getByRole("button", { name: "Copy key" }));
    // Flush the microtask so the catch handler runs before coverage is collected.
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(writeText).toHaveBeenCalledWith("x");
  });
});
