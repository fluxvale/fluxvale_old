import type { Meta, StoryObj } from "@storybook/react-vite";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "./Tabs";

const meta = {
  title: "Components/Tabs",
  component: Tabs,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Tabs>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
  args: { children: null },
  render: () => (
    <Tabs defaultValue="overview" className="w-96">
      <TabsList>
        <TabsTrigger value="overview">Overview</TabsTrigger>
        <TabsTrigger value="logs">Logs</TabsTrigger>
        <TabsTrigger value="backups">Backups</TabsTrigger>
      </TabsList>
      <TabsContent value="overview" className="text-sm text-content-muted">
        Pod health, uptime, and resource usage at a glance.
      </TabsContent>
      <TabsContent value="logs" className="text-sm text-content-muted">
        Streaming container logs with timestamp filtering.
      </TabsContent>
      <TabsContent value="backups" className="text-sm text-content-muted">
        Scheduled snapshots and point-in-time restore.
      </TabsContent>
    </Tabs>
  ),
};
