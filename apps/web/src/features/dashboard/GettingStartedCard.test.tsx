import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { GettingStartedCard } from "./GettingStartedCard";

function renderCard(props: Partial<React.ComponentProps<typeof GettingStartedCard>> = {}) {
  return render(
    <MemoryRouter>
      <GettingStartedCard email="user@fluxvale.com" pods={undefined} isLoading={false} {...props} />
    </MemoryRouter>
  );
}

describe("GettingStartedCard", () => {
  it("renders the loading skeleton while isLoading is true", () => {
    const { container } = renderCard({ isLoading: true });
    expect(container.querySelector(".animate-pulse")).toBeInTheDocument();
  });

  it("renders the 'View Your Apps' CTA when user already has pods", () => {
    renderCard({
      isLoading: false,
      pods: [
        {
          id: "p1",
          name: "app",
          slug: "app",
          image: "nginx",
          port: 80,
          subdomain: null,
          status: "running",
          status_message: null,
          deployed_at: null,
          cpu_cores: "0.5",
          memory_mb: 256,
          storage_gb: 0,
          env_vars: {},
          namespace: null,
          inserted_at: "",
          updated_at: "",
          clusterId: "c1",
          userId: "u1",
        },
      ],
    });
    expect(screen.getByText("View Your Apps")).toBeInTheDocument();
  });

  it("renders the 'Deploy Your First App' CTA when user has no pods", () => {
    renderCard({ isLoading: false, pods: [] });
    expect(screen.getByText("Deploy Your First App")).toBeInTheDocument();
  });
});
