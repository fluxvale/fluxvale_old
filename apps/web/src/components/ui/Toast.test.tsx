import { describe, it, expect, vi } from "vitest";
import { render, screen, fireEvent, act } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { ToastProvider, useToast } from "./Toast";

function ToastButton() {
  const { toast } = useToast();
  return (
    <button type="button" onClick={() => toast({ title: "Saved", description: "Done" })}>
      fire
    </button>
  );
}

describe("Toast", () => {
  it("renders a toast pushed via useToast with title and description", async () => {
    render(
      <ToastProvider>
        <ToastButton />
      </ToastProvider>
    );
    await userEvent.click(screen.getByText("fire"));
    expect(screen.getByText("Saved")).toBeInTheDocument();
    expect(screen.getByText("Done")).toBeInTheDocument();
  });

  it("renders the notification region even when empty, and applies a danger tone accent", async () => {
    function DangerToast() {
      const { toast } = useToast();
      return <button onClick={() => toast({ title: "Failed", tone: "danger" })}>go</button>;
    }
    render(
      <ToastProvider>
        <DangerToast />
      </ToastProvider>
    );
    expect(screen.getByRole("region", { name: "Notifications" })).toBeInTheDocument();
    await userEvent.click(screen.getByText("go"));
    // danger toasts announce as alerts
    expect(screen.getByRole("alert")).toHaveTextContent("Failed");
  });

  it("dismisses a toast via the dismiss button", async () => {
    render(
      <ToastProvider>
        <ToastButton />
      </ToastProvider>
    );
    await userEvent.click(screen.getByText("fire"));
    expect(screen.getByText("Saved")).toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: "Dismiss" }));
    expect(screen.queryByText("Saved")).not.toBeInTheDocument();
  });

  it("runs the action handler then dismisses", async () => {
    const onClick = vi.fn();
    function ActionToast() {
      const { toast } = useToast();
      return (
        <button onClick={() => toast({ title: "Undo?", action: { label: "Undo", onClick } })}>
          go
        </button>
      );
    }
    render(
      <ToastProvider>
        <ActionToast />
      </ToastProvider>
    );
    await userEvent.click(screen.getByText("go"));
    await userEvent.click(screen.getByText("Undo"));
    expect(onClick).toHaveBeenCalled();
    expect(screen.queryByText("Undo?")).not.toBeInTheDocument();
  });

  it("auto-dismisses after the duration", async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    function TimedToast() {
      const { toast } = useToast();
      return <button onClick={() => toast({ title: "Bye", durationMs: 1000 })}>go</button>;
    }
    render(
      <ToastProvider>
        <TimedToast />
      </ToastProvider>
    );
    act(() => {
      fireEvent.click(screen.getByText("go"));
    });
    expect(screen.getByText("Bye")).toBeInTheDocument();
    act(() => {
      vi.advanceTimersByTime(1100);
    });
    expect(screen.queryByText("Bye")).not.toBeInTheDocument();
    vi.useRealTimers();
  });

  it("throws when useToast is called outside the provider", () => {
    const spy = vi.spyOn(console, "error").mockImplementation(() => {});
    function Orphan() {
      useToast();
      return null;
    }
    expect(() => render(<Orphan />)).toThrow(/must be used within <ToastProvider>/);
    spy.mockRestore();
  });
});
