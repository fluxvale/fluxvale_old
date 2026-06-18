import type { Meta, StoryObj } from "@storybook/react-vite";
import { useState } from "react";
import { LogViewer, type LogLine } from "./LogViewer";

const meta = {
  title: "FluxVale/LogViewer",
  component: LogViewer,
  parameters: { layout: "padded" },
  tags: ["autodocs"],
} satisfies Meta<typeof LogViewer>;

export default meta;
type Story = StoryObj<typeof meta>;

const baseLines: LogLine[] = [
  { id: 1, timestamp: "2026-06-18T10:00:01Z", level: "info", message: "Starting Immich v1.120.2" },
  {
    id: 2,
    timestamp: "2026-06-18T10:00:01Z",
    level: "info",
    message: "Loading configuration from /etc/immich/config.json",
  },
  {
    id: 3,
    timestamp: "2026-06-18T10:00:02Z",
    level: "info",
    message: "Connected to PostgreSQL 16.3 at db.internal:5432",
  },
  {
    id: 4,
    timestamp: "2026-06-18T10:00:02Z",
    level: "info",
    message: "Running database migrations…",
  },
  {
    id: 5,
    timestamp: "2026-06-18T10:00:08Z",
    level: "warn",
    message: "Detected 3 stale thumbnails — regenerating",
  },
  {
    id: 6,
    timestamp: "2026-06-18T10:00:09Z",
    level: "info",
    message: "ML service loaded (facial recognition: on)",
  },
  {
    id: 7,
    timestamp: "2026-06-18T10:00:10Z",
    level: "info",
    message: "HTTP server listening on 0.0.0.0:2283",
  },
  {
    id: 8,
    timestamp: "2026-06-18T10:00:11Z",
    level: "error",
    message: "Failed to send telemetry: connection refused (continuing)",
  },
  {
    id: 9,
    timestamp: "2026-06-18T10:00:12Z",
    level: "info",
    message: "Healthcheck passed: GET /api/health → 200 in 14ms",
  },
];

export const Default: Story = {
  args: { lines: baseLines },
  render: () => <LogViewer className="h-80" lines={baseLines} />,
};

export const LiveStream: Story = {
  args: { lines: baseLines },
  render: () => {
    const [lines, setLines] = useState<LogLine[]>(baseLines);
    const [paused, setPaused] = useState(false);
    return (
      <LogViewer
        className="h-80"
        lines={lines}
        paused={paused}
        onTogglePause={setPaused}
        onClear={() => setLines([])}
      />
    );
  },
};

export const NoToolbar: Story = {
  args: {
    lines: baseLines,
    searchable: false,
    showLineNumbers: false,
    className: "h-72",
  },
};

export const Empty: Story = {
  args: {
    lines: [],
    className: "h-72",
  },
};
