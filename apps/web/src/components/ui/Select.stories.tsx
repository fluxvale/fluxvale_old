import type { Meta, StoryObj } from "@storybook/react-vite";
import {
  Select,
  SelectContent,
  SelectGroup,
  SelectItem,
  SelectLabel,
  SelectSeparator,
  SelectTrigger,
  SelectValue,
} from "./Select";

const meta = {
  title: "Components/Select",
  component: Select,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Select>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  render: () => (
    <Select defaultValue="us-east">
      <SelectTrigger className="w-64">
        <SelectValue placeholder="Select a region" />
      </SelectTrigger>
      <SelectContent>
        <SelectItem value="us-east">US East (Virginia)</SelectItem>
        <SelectItem value="us-west">US West (Oregon)</SelectItem>
        <SelectItem value="eu-west">EU West (Ireland)</SelectItem>
        <SelectItem value="ap-south">AP South (Mumbai)</SelectItem>
      </SelectContent>
    </Select>
  ),
};

export const Grouped: Story = {
  render: () => (
    <Select defaultValue="immich">
      <SelectTrigger className="w-64">
        <SelectValue placeholder="Choose an app" />
      </SelectTrigger>
      <SelectContent>
        <SelectGroup>
          <SelectLabel>Photos</SelectLabel>
          <SelectItem value="immich">Immich</SelectItem>
          <SelectItem value="photoprism">PhotoPrism</SelectItem>
        </SelectGroup>
        <SelectSeparator />
        <SelectGroup>
          <SelectLabel>Files</SelectLabel>
          <SelectItem value="nextcloud">Nextcloud</SelectItem>
          <SelectItem value="seafile">Seafile</SelectItem>
        </SelectGroup>
      </SelectContent>
    </Select>
  ),
};

export const Disabled: Story = {
  render: () => (
    <Select disabled>
      <SelectTrigger className="w-64">
        <SelectValue placeholder="Locked at provisioning" />
      </SelectTrigger>
      <SelectContent>
        <SelectItem value="a">Option A</SelectItem>
      </SelectContent>
    </Select>
  ),
};
