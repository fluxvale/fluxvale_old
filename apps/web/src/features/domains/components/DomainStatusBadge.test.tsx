import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { DomainStatusBadge } from "./DomainStatusBadge";
import type { DomainStatus } from "@/api/domain-types";

describe("DomainStatusBadge", () => {
  const cases: [DomainStatus, string][] = [
    ["pending", "Pending"],
    ["verified", "Verifying"],
    ["active", "Active"],
    ["error", "Error"],
  ];

  it.each(cases)("renders status %s as %s", (status, label) => {
    render(<DomainStatusBadge status={status} />);
    expect(screen.getByText(label)).toBeInTheDocument();
  });
});
