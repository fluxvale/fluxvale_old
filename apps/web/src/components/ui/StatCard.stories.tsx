import type { Meta, StoryObj } from "@storybook/react-vite";
import { Cpu, Globe, HardDrive, MemoryStick } from "lucide-react";
import { StatCard } from "./StatCard";

const meta = {
  title: "Components/StatCard",
  component: StatCard,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof StatCard>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: {
    label: "Active pods",
    value: "12",
    delta: { value: "+2 this week", tone: "up" },
  },
};

export const Grid: Story = {
  args: { label: "CPU usage", value: "1.8 / 4 cores" },
  render: () => (
    <div className="grid grid-cols-2 gap-3 w-[640px]">
      <StatCard
        label="CPU usage"
        value="1.8 / 4 cores"
        icon={<Cpu className="h-4 w-4" />}
        delta={{ value: "45%", tone: "neutral" }}
      />
      <StatCard
        label="Memory"
        value="6.2 / 16 GB"
        icon={<MemoryStick className="h-4 w-4" />}
        delta={{ value: "+0.4 GB", tone: "up" }}
      />
      <StatCard
        label="Disk"
        value="84 / 100 GB"
        icon={<HardDrive className="h-4 w-4" />}
        delta={{ value: "84%", tone: "neutral" }}
        footer={<span className="text-warning">Approaching limit</span>}
      />
      <StatCard
        label="Egress (30d)"
        value="142 GB"
        icon={<Globe className="h-4 w-4" />}
        delta={{ value: "-8%", tone: "down" }}
      />
    </div>
  ),
};

export const NegativeDelta: Story = {
  args: {
    label: "Failed deploys (24h)",
    value: "3",
    delta: { value: "+2 vs yesterday", tone: "down" },
  },
};
