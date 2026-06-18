import type { Meta, StoryObj } from "@storybook/react-vite";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "./Accordion";

const meta = {
  title: "Components/Accordion",
  component: Accordion,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Accordion>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: { type: "single" as const },
  render: () => (
    <Accordion type="single" collapsible className="w-[480px]">
      <AccordionItem value="what">
        <AccordionTrigger>What is FluxVale?</AccordionTrigger>
        <AccordionContent>
          FluxVale is a managed hosting platform for open-source apps like Immich, Nextcloud, and
          Vaultwarden. You pick an app, we run it.
        </AccordionContent>
      </AccordionItem>
      <AccordionItem value="cost">
        <AccordionTrigger>How much does it cost?</AccordionTrigger>
        <AccordionContent>
          Pricing is per-pod, starting at $2 / month. You pay only for the resources your pod
          actually consumes.
        </AccordionContent>
      </AccordionItem>
      <AccordionItem value="data">
        <AccordionTrigger>Where is my data stored?</AccordionTrigger>
        <AccordionContent>
          Your data lives in the region you select at deploy time. We never move or replicate it
          without your explicit opt-in.
        </AccordionContent>
      </AccordionItem>
    </Accordion>
  ),
};

export const MultipleOpen: Story = {
  args: { type: "multiple" as const },
  render: () => (
    <Accordion type="multiple" className="w-[480px]" defaultValue={["backup"]}>
      <AccordionItem value="backup">
        <AccordionTrigger>Automatic backups</AccordionTrigger>
        <AccordionContent>
          Daily snapshots are enabled by default and retained for 30 days.
        </AccordionContent>
      </AccordionItem>
      <AccordionItem value="restore">
        <AccordionTrigger>Restoring from backup</AccordionTrigger>
        <AccordionContent>One-click restore from the pod's Backups tab.</AccordionContent>
      </AccordionItem>
    </Accordion>
  ),
};
