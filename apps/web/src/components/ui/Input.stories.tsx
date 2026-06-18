import type { Meta, StoryObj } from "@storybook/react-vite";
import { Input } from "./Input";

const meta = {
  title: "Components/Input",
  component: Input,
  parameters: { layout: "padded" },
  tags: ["autodocs"],
  argTypes: {
    inputSize: { control: "select", options: ["sm", "md", "lg"] },
    disabled: { control: "boolean" },
  },
} satisfies Meta<typeof Input>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: { label: "Pod name", placeholder: "my-immich-instance" },
};

export const WithHint: Story = {
  args: {
    label: "Domain",
    placeholder: "immich.fluxvale.app",
    hint: "Lowercase letters, numbers, and hyphens only.",
  },
};

export const WithError: Story = {
  args: {
    label: "Subdomain",
    defaultValue: "Bad Name!",
    error: "Subdomains can only contain a-z, 0-9, and hyphens.",
  },
};

export const Sizes: Story = {
  render: () => (
    <div className="flex w-80 flex-col gap-4">
      <Input inputSize="sm" label="Small" placeholder="sm" />
      <Input inputSize="md" label="Medium" placeholder="md" />
      <Input inputSize="lg" label="Large" placeholder="lg" />
    </div>
  ),
};

export const Disabled: Story = {
  args: { label: "Region", defaultValue: "us-east-1", disabled: true },
};
