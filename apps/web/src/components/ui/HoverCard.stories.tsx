import type { Meta, StoryObj } from "@storybook/react-vite";
import { HoverCard, HoverCardContent, HoverCardTrigger } from "./HoverCard";

const meta = {
  title: "Components/HoverCard",
  component: HoverCard,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof HoverCard>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  render: () => (
    <HoverCard>
      <HoverCardTrigger asChild>
        <button className="text-sm font-medium text-primary underline decoration-dotted underline-offset-4 hover:decoration-solid">
          immich v1.120.2
        </button>
      </HoverCardTrigger>
      <HoverCardContent>
        <div className="flex flex-col gap-1.5">
          <div className="text-sm font-semibold text-content">Immich v1.120.2</div>
          <p className="text-xs text-content-muted">
            Self-hosted photo and video backup. Released 2 days ago. Includes ML face recognition
            and shared album fixes.
          </p>
          <div className="mt-1 flex items-center gap-2 text-xs text-content-subtle">
            <span>★ 50.4k</span>
            <span>·</span>
            <span>MIT</span>
            <span>·</span>
            <span>Updated 2026-06-16</span>
          </div>
        </div>
      </HoverCardContent>
    </HoverCard>
  ),
};
