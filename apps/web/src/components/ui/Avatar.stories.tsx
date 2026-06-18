import type { Meta, StoryObj } from "@storybook/react-vite";
import { Avatar } from "./Avatar";

const meta = {
  title: "Components/Avatar",
  component: Avatar,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
  argTypes: {
    size: { control: "select", options: ["xs", "sm", "md", "lg", "xl"] },
  },
} satisfies Meta<typeof Avatar>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Initials: Story = {
  args: { name: "Terence Logan", size: "md" },
};

export const Image: Story = {
  args: {
    src: "https://i.pravatar.cc/96?img=12",
    alt: "Ada Lovelace",
    size: "lg",
  },
};

export const Sizes: Story = {
  render: () => (
    <div className="flex items-end gap-3">
      <Avatar size="xs" name="Ab Cde" />
      <Avatar size="sm" name="Ab Cde" />
      <Avatar size="md" name="Terence Logan" />
      <Avatar size="lg" name="Terence Logan" />
      <Avatar size="xl" name="Flux Vale" />
    </div>
  ),
};
