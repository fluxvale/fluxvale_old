import type { Meta, StoryObj } from "@storybook/react-vite";
import { DeploymentStepper } from "./DeploymentStepper";

const meta = {
  title: "FluxVale/DeploymentStepper",
  component: DeploymentStepper,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof DeploymentStepper>;

export default meta;
type Story = StoryObj<typeof meta>;

export const InProgress: Story = {
  args: {
    title: "Deploying my-immich…",
    className: "w-96",
    steps: [
      {
        key: "pull",
        label: "Pull image ghcr.io/immich-app/immich-server:v1.120.2",
        status: "done",
      },
      { key: "volume", label: "Provision 100 GB volume in us-east", status: "done" },
      { key: "tls", label: "Issue TLS certificate for my-immich.fluxvale.app", status: "done" },
      { key: "migrate", label: "Run database migrations", status: "active", detail: "Step 3 / 14" },
      { key: "healthcheck", label: "Wait for healthcheck", status: "pending" },
      { key: "live", label: "Pod is live", status: "pending" },
    ],
  },
};

export const Completed: Story = {
  args: {
    title: "my-immich deployed successfully",
    className: "w-96",
    steps: [
      {
        key: "pull",
        label: "Pull image ghcr.io/immich-app/immich-server:v1.120.2",
        status: "done",
      },
      { key: "volume", label: "Provision 100 GB volume in us-east", status: "done" },
      { key: "tls", label: "Issue TLS certificate for my-immich.fluxvale.app", status: "done" },
      {
        key: "migrate",
        label: "Run database migrations",
        status: "done",
        detail: "14 / 14 migrations applied",
      },
      { key: "healthcheck", label: "Wait for healthcheck", status: "done" },
      { key: "live", label: "Pod is live at my-immich.fluxvale.app", status: "done" },
    ],
  },
};

export const Failed: Story = {
  args: {
    title: "Deploy failed",
    className: "w-96",
    steps: [
      {
        key: "pull",
        label: "Pull image ghcr.io/immich-app/immich-server:v1.120.2",
        status: "done",
      },
      { key: "volume", label: "Provision 100 GB volume in us-east", status: "done" },
      { key: "tls", label: "Issue TLS certificate", status: "done" },
      {
        key: "migrate",
        label: "Run database migrations",
        status: "error",
        detail: "syntax error at line 42 of 003_initial_schema.sql",
      },
      { key: "healthcheck", label: "Wait for healthcheck", status: "pending" },
    ],
  },
};

export const Skipped: Story = {
  args: {
    className: "w-96",
    steps: [
      { key: "pull", label: "Pull image", status: "done", detail: "Already cached locally" },
      {
        key: "volume",
        label: "Provision volume",
        status: "skipped",
        detail: "Reused existing volume",
      },
      { key: "tls", label: "Issue TLS certificate", status: "done" },
      {
        key: "migrate",
        label: "Run database migrations",
        status: "done",
        detail: "No new migrations",
      },
      { key: "live", label: "Pod is live", status: "done" },
    ],
  },
};
