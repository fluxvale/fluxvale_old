import type { Meta, StoryObj } from "@storybook/react-vite";
import { Slider } from "./Slider";

const meta = {
  title: "Components/Slider",
  component: Slider,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Slider>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: {
    defaultValue: [50],
    max: 100,
    step: 1,
    className: "w-80",
  },
};

export const Range: Story = {
  args: {
    defaultValue: [25, 75],
    max: 100,
    step: 1,
    className: "w-80",
  },
};

export const Memory: Story = {
  render: () => (
    <div className="flex w-96 flex-col gap-2">
      <div className="flex justify-between text-sm">
        <span className="text-content-muted">RAM limit</span>
        <span className="font-medium text-content">2 GB</span>
      </div>
      <Slider defaultValue={[2]} min={0.5} max={16} step={0.5} />
      <div className="flex justify-between text-xs text-content-subtle">
        <span>0.5 GB</span>
        <span>16 GB</span>
      </div>
    </div>
  ),
};

export const Disabled: Story = {
  args: {
    defaultValue: [40],
    disabled: true,
    className: "w-80",
  },
};
