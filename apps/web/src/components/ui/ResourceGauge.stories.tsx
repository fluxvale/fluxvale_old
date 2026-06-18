import type { Meta, StoryObj } from "@storybook/react-vite";
import { ResourceGauge } from "./ResourceGauge";

const meta = {
  title: "FluxVale/ResourceGauge",
  component: ResourceGauge,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof ResourceGauge>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: {
    value: 0.45,
    label: "CPU",
    detail: "1.8 / 4 cores",
  },
};

export const Warning: Story = {
  args: {
    value: 0.82,
    label: "Memory",
    detail: "13.1 / 16 GB",
  },
};

export const Critical: Story = {
  args: {
    value: 0.96,
    label: "Disk",
    detail: "96 / 100 GB",
  },
};

export const Dashboard: Story = {
  args: { value: 0.45, label: "CPU" },
  render: () => (
    <div className="flex gap-8">
      <ResourceGauge value={0.45} label="CPU" detail="1.8 / 4 cores" />
      <ResourceGauge value={0.62} label="Memory" detail="9.9 / 16 GB" />
      <ResourceGauge value={0.84} label="Disk" detail="84 / 100 GB" />
    </div>
  ),
};

export const Sizes: Story = {
  args: { value: 0.5, label: "Small" },
  render: () => (
    <div className="flex items-end gap-8">
      <ResourceGauge size="sm" value={0.5} label="Small" />
      <ResourceGauge size="md" value={0.7} label="Medium" />
      <ResourceGauge size="lg" value={0.9} label="Large" />
    </div>
  ),
};
