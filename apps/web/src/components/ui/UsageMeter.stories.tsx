import type { Meta, StoryObj } from "@storybook/react-vite";
import { UsageMeter } from "./UsageMeter";

const meta = {
  title: "FluxVale/UsageMeter",
  component: UsageMeter,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof UsageMeter>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Percent: Story = {
  args: {
    value: 84,
    label: "Disk usage",
    format: "percent" as const,
  },
};

export const Fraction: Story = {
  args: {
    value: 8,
    max: 10,
    label: "Pods",
    detail: "8 / 10 pods",
    format: "fraction" as const,
  },
};

export const Warning: Story = {
  args: {
    value: 78,
    label: "Memory",
    detail: "12.5 / 16 GB",
  },
};

export const Critical: Story = {
  args: {
    value: 95,
    label: "Disk",
    detail: "95 / 100 GB",
  },
};

export const Stack: Story = {
  args: { value: 84 },
  render: () => (
    <div className="flex w-72 flex-col gap-4">
      <UsageMeter label="Pods" value={8} max={10} format="fraction" detail="8 / 10" />
      <UsageMeter label="Memory" value={9.9} max={16} format="fraction" detail="9.9 / 16 GB" />
      <UsageMeter label="Disk" value={84} max={100} format="fraction" detail="84 / 100 GB" />
      <UsageMeter
        label="Egress (30d)"
        value={142}
        max={500}
        format="fraction"
        detail="142 / 500 GB"
      />
    </div>
  ),
};
