import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "./Button";
import { Tip, Tooltip, TooltipContent, TooltipProvider, TooltipTrigger } from "./Tooltip";

const meta = {
  title: "Components/Tooltip",
  component: TooltipProvider,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof TooltipProvider>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Basic: Story = {
  args: { children: null },
  render: () => (
    <TooltipProvider>
      <Tooltip>
        <TooltipTrigger asChild>
          <Button variant="ghost" size="sm">
            Hover me
          </Button>
        </TooltipTrigger>
        <TooltipContent>Refreshes the live log stream</TooltipContent>
      </Tooltip>
    </TooltipProvider>
  ),
};

export const TipShortcut: Story = {
  args: { children: null },
  render: () => (
    <TooltipProvider>
      <Tip
        content={
          <span>
            Save <kbd className="ml-1 font-mono text-[10px]">⌘S</kbd>
          </span>
        }
      >
        <Button size="sm">Save changes</Button>
      </Tip>
    </TooltipProvider>
  ),
};

export const SideVariants: Story = {
  args: { children: null },
  render: () => (
    <TooltipProvider delayDuration={0}>
      <div className="flex gap-6">
        <Tip side="top" content="Top">
          <Button variant="ghost" size="sm">
            Top
          </Button>
        </Tip>
        <Tip side="right" content="Right">
          <Button variant="ghost" size="sm">
            Right
          </Button>
        </Tip>
        <Tip side="bottom" content="Bottom">
          <Button variant="ghost" size="sm">
            Bottom
          </Button>
        </Tip>
        <Tip side="left" content="Left">
          <Button variant="ghost" size="sm">
            Left
          </Button>
        </Tip>
      </div>
    </TooltipProvider>
  ),
};
