import type { Meta, StoryObj } from "@storybook/react-vite";
import { RadioGroup, RadioOption } from "./RadioGroup";

const meta = {
  title: "Components/RadioGroup",
  component: RadioGroup,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof RadioGroup>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Options: Story = {
  render: () => (
    <RadioGroup defaultValue="us-east">
      <RadioOption
        value="us-east"
        label="US East (Virginia)"
        description="Lowest latency for North America"
      />
      <RadioOption
        value="eu-west"
        label="EU West (Ireland)"
        description="GDPR-resident by default"
      />
      <RadioOption
        value="ap-south"
        label="AP South (Mumbai)"
        description="Best for India / SEA traffic"
      />
    </RadioGroup>
  ),
};

export const Simple: Story = {
  render: () => (
    <RadioGroup defaultValue="monthly" className="flex-row gap-6">
      <RadioOption value="monthly" label="Monthly" />
      <RadioOption value="yearly" label="Yearly" />
    </RadioGroup>
  ),
};

export const Disabled: Story = {
  render: () => (
    <RadioGroup defaultValue="a">
      <RadioOption value="a" label="Available option" />
      <RadioOption value="b" label="Disabled option" disabled />
    </RadioGroup>
  ),
};

export const Sizes: Story = {
  render: () => (
    <div className="flex flex-col gap-4">
      <RadioGroup defaultValue="a-sm">
        <RadioOption value="a-sm" label="Small" size="sm" />
      </RadioGroup>
      <RadioGroup defaultValue="a-md">
        <RadioOption value="a-md" label="Medium" size="md" />
      </RadioGroup>
    </div>
  ),
};
