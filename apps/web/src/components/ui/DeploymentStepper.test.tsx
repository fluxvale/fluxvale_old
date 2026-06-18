import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { DeploymentStepper, type DeploymentStep } from "./DeploymentStepper";

describe("DeploymentStepper", () => {
  it("renders the title and each step label", () => {
    const steps: DeploymentStep[] = [
      { key: "pull", label: "Pulling image", status: "done" },
      { key: "start", label: "Starting", status: "active", detail: "12s" },
      { key: "health", label: "Health check", status: "pending" },
    ];
    render(<DeploymentStepper steps={steps} title="Deploying vaultwarden…" />);
    expect(screen.getByText("Deploying vaultwarden…")).toBeInTheDocument();
    expect(screen.getByText("Pulling image")).toBeInTheDocument();
    expect(screen.getByText("12s")).toBeInTheDocument();
  });

  it("renders error and skipped statuses", () => {
    const steps: DeploymentStep[] = [
      { key: "a", label: "Failed", status: "error" },
      { key: "b", label: "Skipped", status: "skipped" },
    ];
    render(<DeploymentStepper steps={steps} />);
    expect(screen.getByText("Failed")).toBeInTheDocument();
    expect(screen.getByText("Skipped")).toBeInTheDocument();
  });
});
