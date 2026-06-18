import type { Meta, StoryObj } from "@storybook/react-vite";
import { Check } from "lucide-react";
import { List, ListItem } from "./List";

const meta = {
  title: "Components/List",
  component: List,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof List>;

export default meta;
type Story = StoryObj<typeof meta>;

export const FeatureChecklist: Story = {
  render: () => (
    <List className="w-80">
      <ListItem marker={<Check className="h-4 w-4 text-success" />}>
        Daily automatic backups (30-day retention)
      </ListItem>
      <ListItem marker={<Check className="h-4 w-4 text-success" />}>
        Free TLS / Let's Encrypt certificates
      </ListItem>
      <ListItem marker={<Check className="h-4 w-4 text-success" />}>
        One-click updates to the latest app version
      </ListItem>
      <ListItem marker={<Check className="h-4 w-4 text-success" />}>
        Custom domain support with auto-renewing certs
      </ListItem>
    </List>
  ),
};

export const Ordered: Story = {
  render: () => (
    <List variant="ordered" className="w-80 list-decimal pl-5">
      <ListItem>Pull the latest app image from the registry</ListItem>
      <ListItem>Provision a volume in your chosen region</ListItem>
      <ListItem>Run database migrations</ListItem>
      <ListItem>Start the container and wait for healthcheck</ListItem>
    </List>
  ),
};

export const Unordered: Story = {
  render: () => (
    <List variant="unordered" className="w-80 list-disc pl-5">
      <ListItem>US East (Virginia)</ListItem>
      <ListItem>EU West (Ireland)</ListItem>
      <ListItem>AP South (Mumbai)</ListItem>
    </List>
  ),
};
