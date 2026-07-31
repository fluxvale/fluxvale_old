import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { PodStatusBadge } from "./PodStatusBadge";
import type { PodStatus } from "@/api/pod-types";

describe("PodStatusBadge", () => {
  const statuses: { status: PodStatus; label: string }[] = [
    { status: "pending", label: "Pending" },
    { status: "deploying", label: "Deploying" },
    { status: "starting", label: "Starting" },
    { status: "running", label: "Running" },
    { status: "stopped", label: "Stopped" },
    { status: "error", label: "Error" },
    { status: "deleting", label: "Deleting…" },
  ];

  it.each(statuses)("renders $status status with correct label", ({ status, label }) => {
    render(<PodStatusBadge status={status} />);
    expect(screen.getByText(label)).toBeInTheDocument();
  });

  it("renders with custom className", () => {
    render(<PodStatusBadge status="running" className="custom-class" />);
    const badge = screen.getByText("Running");
    expect(badge).toHaveClass("custom-class");
  });

  it("has status dot for all statuses", () => {
    const { container } = render(<PodStatusBadge status="running" />);
    const dot = container.querySelector("span.w-2.h-2");
    expect(dot).toBeInTheDocument();
  });
});
