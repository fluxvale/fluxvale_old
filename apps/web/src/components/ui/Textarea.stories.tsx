import type { Meta, StoryObj } from "@storybook/react-vite";
import { Textarea } from "./Textarea";

const meta = {
  title: "Components/Textarea",
  component: Textarea,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
  argTypes: {
    textareaSize: { control: "select", options: ["sm", "md", "lg"] },
    disabled: { control: "boolean" },
  },
} satisfies Meta<typeof Textarea>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: {
    label: "Description",
    placeholder: "Describe your pod…",
    rows: 4,
  },
};

export const WithHint: Story = {
  args: {
    label: "Environment variables (one KEY=value per line)",
    placeholder: `DATABASE_URL=postgres://…\nREDIS_URL=redis://…`,
    hint: "Lines starting with # are ignored",
  },
};

export const WithError: Story = {
  args: {
    label: "Compose file",
    defaultValue: "services:",
    error: "YAML is invalid — missing top-level 'services' mapping",
  },
};

export const Disabled: Story = {
  args: {
    label: "Read-only notes",
    defaultValue: "Locked at provisioning time.",
    disabled: true,
  },
};
