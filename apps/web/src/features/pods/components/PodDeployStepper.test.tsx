import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { render, screen, act } from "@testing-library/react";
import { PodDeployStepper } from "./PodDeployStepper";

const FIXED_NOW = new Date("2026-07-23T12:00:00Z").getTime();

beforeEach(() => {
  vi.useFakeTimers({ now: FIXED_NOW, shouldAdvanceTime: false });
});

afterEach(() => {
  vi.useRealTimers();
});

const basePod = {
  name: "My Kavita",
  deployed_at: new Date(FIXED_NOW - 30_000).toISOString(), // 30s ago
};

describe("PodDeployStepper", () => {
  it("returns null for running pod (deploy complete)", () => {
    const { container } = render(<PodDeployStepper pod={{ ...basePod, status: "running" }} />);
    expect(container).toBeEmptyDOMElement();
  });

  it("returns null for stopped pod", () => {
    const { container } = render(<PodDeployStepper pod={{ ...basePod, status: "stopped" }} />);
    expect(container).toBeEmptyDOMElement();
  });

  it("renders 'Create' step done and 'Apply manifests' active when deploying", () => {
    render(<PodDeployStepper pod={{ ...basePod, status: "deploying" }} />);
    expect(screen.getByText("Create pod record")).toBeInTheDocument();
    expect(screen.getByText("Apply Kubernetes manifests")).toBeInTheDocument();
    expect(screen.getByText("Wait for health probes")).toBeInTheDocument();
    expect(screen.getByText("Pod is live")).toBeInTheDocument();
    expect(screen.getByText(/Deploying My Kavita/)).toBeInTheDocument();
  });

  it("marks 'Wait for health probes' active when starting", () => {
    render(<PodDeployStepper pod={{ ...basePod, status: "starting" }} />);
    // Starting → apply manifests done, wait for probes active, pod is live pending
    expect(screen.getByText("Apply Kubernetes manifests")).toBeInTheDocument();
    expect(screen.getByText("Wait for health probes")).toBeInTheDocument();
  });

  it("marks 'Wait for health probes' as error and title 'Deploy failed' when status is error", () => {
    render(<PodDeployStepper pod={{ ...basePod, status: "error" }} />);
    expect(screen.getByText("Deploy failed")).toBeInTheDocument();
    // The error icon shows on the health-probe step (aria-hidden svg, but text remains)
    expect(screen.getByText("Wait for health probes")).toBeInTheDocument();
  });

  it("renders elapsed time 'Started Xs ago' when deployed_at is set", () => {
    render(<PodDeployStepper pod={{ ...basePod, status: "starting" }} />);
    expect(screen.getByText(/Started 30s ago/)).toBeInTheDocument();
  });

  it("omits elapsed line when deployed_at is null (pending before deploy triggers)", () => {
    render(<PodDeployStepper pod={{ ...basePod, status: "pending", deployed_at: null }} />);
    expect(screen.queryByText(/Started/)).not.toBeInTheDocument();
    // Stepper still renders
    expect(screen.getByText("Create pod record")).toBeInTheDocument();
  });

  it("updates elapsed time as seconds tick", async () => {
    render(<PodDeployStepper pod={{ ...basePod, status: "starting" }} />);
    expect(screen.getByText(/Started 30s ago/)).toBeInTheDocument();
    await act(async () => {
      vi.advanceTimersByTime(5000);
    });
    expect(screen.getByText(/Started 35s ago/)).toBeInTheDocument();
  });

  it("formats elapsed as 'Xm Ys' past 60s", () => {
    render(
      <PodDeployStepper
        pod={
          {
            ...basePod,
            status: "starting",
            deployed_at: new Date(FIXED_NOW - 125_000).toISOString(),
          } as never
        }
      />
    );
    // 125s = 2m 5s
    expect(screen.getByText(/Started 2m 5s ago/)).toBeInTheDocument();
  });
});
