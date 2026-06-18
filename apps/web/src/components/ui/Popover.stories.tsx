import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "./Button";
import { Input } from "./Input";
import { Popover, PopoverContent, PopoverTrigger } from "./Popover";

const meta = {
  title: "Components/Popover",
  component: Popover,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Popover>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  render: () => (
    <Popover>
      <PopoverTrigger asChild>
        <Button variant="secondary">Set custom domain</Button>
      </PopoverTrigger>
      <PopoverContent className="w-80">
        <div className="flex flex-col gap-3">
          <div className="text-sm font-medium text-content">Custom domain</div>
          <Input
            placeholder="photos.example.com"
            hint="A / CNAME record must point to fluxvale.app"
          />
          <Button size="sm" className="self-end">
            Verify
          </Button>
        </div>
      </PopoverContent>
    </Popover>
  ),
};

export const AlignVariants: Story = {
  render: () => (
    <div className="flex gap-8">
      <Popover>
        <PopoverTrigger asChild>
          <Button variant="ghost" size="sm">
            Align Start
          </Button>
        </PopoverTrigger>
        <PopoverContent align="start">Aligned to the start of the trigger.</PopoverContent>
      </Popover>
      <Popover>
        <PopoverTrigger asChild>
          <Button variant="ghost" size="sm">
            Align Center
          </Button>
        </PopoverTrigger>
        <PopoverContent align="center">Aligned to the center of the trigger.</PopoverContent>
      </Popover>
      <Popover>
        <PopoverTrigger asChild>
          <Button variant="ghost" size="sm">
            Align End
          </Button>
        </PopoverTrigger>
        <PopoverContent align="end">Aligned to the end of the trigger.</PopoverContent>
      </Popover>
    </div>
  ),
};
