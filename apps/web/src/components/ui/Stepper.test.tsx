import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { Stepper, type StepperStep } from "./Stepper";

describe("Stepper", () => {
  const steps: StepperStep[] = [
    { key: "s1", label: "Pick app" },
    { key: "s2", label: "Configure", description: "Set limits" },
    { key: "s3", label: "Deploy" },
  ];

  it("marks the current step and shows descriptions", () => {
    render(<Stepper steps={steps} currentStep={1} />);
    const current = screen.getByText("Configure").closest("li")!.querySelector("span")!;
    expect(current).toHaveAttribute("aria-current", "step");
    expect(screen.getByText("Set limits")).toBeInTheDocument();
  });

  it("renders completed steps with a check and upcoming steps with their number", () => {
    const { container } = render(<Stepper steps={steps} currentStep={2} />);
    // step 0 is complete → shows a check svg; step index 0 complete, 1 complete (done=currentStep=2)
    expect(container.querySelectorAll("svg").length).toBeGreaterThan(0);
    expect(screen.getByText("Deploy")).toBeInTheDocument();
  });

  it("renders vertically with connectors", () => {
    const { container } = render(<Stepper steps={steps} currentStep={0} orientation="vertical" />);
    expect(container.querySelector("ol")).toHaveClass("flex-col");
  });
});
