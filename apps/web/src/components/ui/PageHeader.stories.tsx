import type { Meta, StoryObj } from "@storybook/react-vite";
import { PageHeader } from "./PageHeader";

const meta = {
  title: "Components/PageHeader",
  component: PageHeader,
  parameters: {
    layout: "padded",
  },
  tags: ["autodocs"],
} satisfies Meta<typeof PageHeader>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: {
    title: "Pods",
    description: "Manage your running containers and their lifecycle.",
  },
};

export const WithoutDescription: Story = {
  args: {
    title: "Settings",
  },
};

export const WithActions: Story = {
  args: {
    title: "Dashboard",
    description: "An overview of your platform usage.",
    actions: <button className="rounded-md bg-primary px-4 py-2 text-on-primary">New Pod</button>,
  },
};

export const WithBreadcrumbs: Story = {
  args: {
    title: "my-app",
    description: "Pod detail, configuration, and lifecycle.",
    breadcrumbs: (
      <nav className="text-sm text-content-muted">
        <span>Pods</span> <span className="mx-1">/</span> <span>my-app</span>
      </nav>
    ),
  },
};

export const WithBreadcrumbsAndActions: Story = {
  args: {
    title: "my-app",
    description: "Pod detail, configuration, and lifecycle.",
    breadcrumbs: (
      <nav className="text-sm text-content-muted">
        <span>Pods</span> <span className="mx-1">/</span> <span>my-app</span>
      </nav>
    ),
    actions: (
      <div className="flex gap-2">
        <button className="rounded-md border border-border px-3 py-1.5 text-content">
          Restart
        </button>
        <button className="rounded-md bg-danger px-4 py-2 text-on-primary">Delete</button>
      </div>
    ),
  },
};
