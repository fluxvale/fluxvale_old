import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { PlanCard, type Plan } from "./PlanCard";

describe("PlanCard", () => {
  const plan: Plan = {
    id: "pro",
    name: "Pro",
    price: "$19",
    cadence: "/mo",
    description: "For power users.",
    features: [
      { label: "8 GB RAM", included: true },
      { label: "Priority support", included: false },
    ],
  };

  it("renders price/cadence, features, and the default CTA", () => {
    render(<PlanCard plan={plan} />);
    expect(screen.getByText("$19")).toBeInTheDocument();
    expect(screen.getByText("/mo")).toBeInTheDocument();
    expect(screen.getByText("8 GB RAM")).toBeInTheDocument();
    expect(screen.getByText("Priority support")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Choose plan" })).toBeInTheDocument();
  });

  it("highlights the featured plan with a badge and primary CTA", () => {
    render(<PlanCard plan={{ ...plan, featured: true }} featuredBadge="Most popular" />);
    expect(screen.getByText("Most popular")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Choose plan" })).toBeInTheDocument();
  });

  it("respects a custom ctaLabel and ctaDisabled", () => {
    render(<PlanCard plan={{ ...plan, ctaLabel: "Current plan", ctaDisabled: true }} />);
    const cta = screen.getByRole("button", { name: "Current plan" });
    expect(cta).toBeDisabled();
  });

  it("fires onSelect with the plan id", async () => {
    const user = userEvent.setup();
    const onSelect = vi.fn();
    render(<PlanCard plan={plan} onSelect={onSelect} />);
    await user.click(screen.getByRole("button", { name: "Choose plan" }));
    expect(onSelect).toHaveBeenCalledWith("pro");
  });
});
