import type { Meta, StoryObj } from "@storybook/react-vite";
import { Checkbox } from "./Checkbox";

const meta = {
  title: "Components/Checkbox",
  component: Checkbox,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
  argTypes: {
    size: { control: "select", options: ["sm", "md"] },
    disabled: { control: "boolean" },
  },
} satisfies Meta<typeof Checkbox>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: { defaultChecked: true },
};

export const Small: Story = {
  args: { size: "sm", defaultChecked: true },
};

export const Indeterminate: Story = {
  args: { checked: "indeterminate" },
};

export const Disabled: Story = {
  args: { disabled: true },
};

export const WithLabel: Story = {
  render: () => (
    <label className="flex items-center gap-2 text-sm text-content">
      <Checkbox id="agree" defaultChecked />
      <span>I agree to the Terms of Service</span>
    </label>
  ),
};

export const Sizes: Story = {
  render: () => (
    <div className="flex flex-col gap-3">
      <div className="flex items-center gap-2">
        <Checkbox size="sm" defaultChecked />
        <span className="text-sm">Small (sm)</span>
      </div>
      <div className="flex items-center gap-2">
        <Checkbox size="md" defaultChecked />
        <span className="text-sm">Medium (md)</span>
      </div>
    </div>
  ),
};
