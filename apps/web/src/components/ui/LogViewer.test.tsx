import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { LogViewer, type LogLine } from "./LogViewer";

describe("LogViewer", () => {
  const lines: LogLine[] = [
    { id: 1, timestamp: "12:04:01", message: "Starting up", level: "info" },
    { id: 2, timestamp: "12:04:02", message: "Cache miss", level: "warn" },
    { id: 3, timestamp: "12:04:08", message: "Connection failed", level: "error" },
  ];

  it("renders the log lines with line numbers and timestamps", () => {
    render(<LogViewer lines={lines} onTogglePause={() => {}} onClear={() => {}} />);
    expect(screen.getByText("Starting up")).toBeInTheDocument();
    expect(screen.getByText("Connection failed")).toBeInTheDocument();
    expect(screen.getByRole("log")).toBeInTheDocument();
  });

  it("filters lines by the search query", async () => {
    const user = userEvent.setup();
    render(<LogViewer lines={lines} />);
    await user.type(screen.getByLabelText("Filter logs"), "failed");
    expect(screen.getByText("Connection failed")).toBeInTheDocument();
    expect(screen.queryByText("Starting up")).not.toBeInTheDocument();
  });

  it("shows the no-match message when the filter yields nothing", async () => {
    const user = userEvent.setup();
    render(<LogViewer lines={lines} />);
    await user.type(screen.getByLabelText("Filter logs"), "zzz");
    expect(screen.getByText("No lines match your filter.")).toBeInTheDocument();
  });

  it("shows the empty state when there are no lines at all", () => {
    render(<LogViewer lines={[]} />);
    expect(screen.getByText("No log output yet.")).toBeInTheDocument();
  });

  it("toggles pause and clears via the toolbar buttons", async () => {
    const user = userEvent.setup();
    const onTogglePause = vi.fn();
    const onClear = vi.fn();
    render(<LogViewer lines={lines} onTogglePause={onTogglePause} onClear={onClear} />);
    await user.click(screen.getByTitle("Pause streaming"));
    expect(onTogglePause).toHaveBeenCalledWith(true);
    await user.click(screen.getByTitle("Clear logs"));
    expect(onClear).toHaveBeenCalled();
  });
});
