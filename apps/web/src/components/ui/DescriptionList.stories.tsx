import type { Meta, StoryObj } from "@storybook/react-vite";
import { DescriptionList } from "./DescriptionList";

const meta = {
  title: "Components/DescriptionList",
  component: DescriptionList,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof DescriptionList>;

export default meta;
type Story = StoryObj<typeof meta>;

export const PodDetails: Story = {
  args: { items: [{ term: "Name", description: "my-immich" }] },
  render: () => (
    <DescriptionList
      className="w-[420px] rounded-lg border border-border p-4"
      labelWidth="narrow"
      items={[
        { term: "Name", description: "my-immich" },
        { term: "App", description: "Immich v1.120.2" },
        { term: "Region", description: "US East (Virginia)" },
        { term: "Status", description: "Running" },
        { term: "URL", description: "my-immich.fluxvale.app" },
        { term: "Created", description: "Jun 14, 2026" },
      ]}
    />
  ),
};

export const Billing: Story = {
  args: { items: [{ term: "Plan", description: "Pro (annual)" }] },
  render: () => (
    <DescriptionList
      className="w-[420px] rounded-lg border border-border p-4"
      labelWidth="wide"
      items={[
        { term: "Plan", description: "Pro (annual)" },
        { term: "Next renewal", description: "Dec 12, 2026" },
        { term: "Amount", description: "$240.00 / year" },
        { term: "Payment method", description: "Visa ending 4242" },
      ]}
    />
  ),
};
