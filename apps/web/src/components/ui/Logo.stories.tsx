import type { Meta, StoryObj } from "@storybook/react-vite";
import { Logo } from "./Logo";

const meta = {
  title: "Components/Logo",
  component: Logo,
  parameters: {
    layout: "centered",
  },
  tags: ["autodocs"],
  argTypes: {
    variant: {
      control: "select",
      options: ["full", "mark", "tagline"],
    },
    size: {
      control: "select",
      options: ["sm", "md", "lg"],
    },
  },
} satisfies Meta<typeof Logo>;

export default meta;
type Story = StoryObj<typeof meta>;

export const FullDefault: Story = {
  args: {
    variant: "full",
    size: "md",
  },
};

export const MarkOnly: Story = {
  args: {
    variant: "mark",
    size: "md",
  },
};

export const WithTagline: Story = {
  args: {
    variant: "tagline",
    size: "md",
  },
};

export const Small: Story = {
  args: {
    variant: "full",
    size: "sm",
  },
};

export const Large: Story = {
  args: {
    variant: "full",
    size: "lg",
  },
};

export const LargeTagline: Story = {
  args: {
    variant: "tagline",
    size: "lg",
  },
};
