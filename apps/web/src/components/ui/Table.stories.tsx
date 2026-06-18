import type { Meta, StoryObj } from "@storybook/react-vite";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "./Table";
import { Badge } from "./Badge";

const meta = {
  title: "Components/Table",
  component: Table,
  parameters: { layout: "padded" },
  tags: ["autodocs"],
} satisfies Meta<typeof Table>;

export default meta;
type Story = StoryObj<typeof meta>;

const rows = [
  { name: "Immich", region: "us-east-1", status: "Running", plan: "Standard" },
  { name: "Nextcloud", region: "eu-west-2", status: "Running", plan: "Standard" },
  { name: "Vaultwarden", region: "us-east-1", status: "Stopped", plan: "Micro" },
];

export const Default: Story = {
  render: () => (
    <div className="rounded-xl border border-border">
      <Table>
        <TableHeader>
          <TableRow>
            <TableHead>Pod</TableHead>
            <TableHead>Region</TableHead>
            <TableHead>Plan</TableHead>
            <TableHead>Status</TableHead>
          </TableRow>
        </TableHeader>
        <TableBody>
          {rows.map((r) => (
            <TableRow key={r.name}>
              <TableCell className="font-medium">{r.name}</TableCell>
              <TableCell className="text-content-muted">{r.region}</TableCell>
              <TableCell className="text-content-muted">{r.plan}</TableCell>
              <TableCell>
                <Badge variant={r.status === "Running" ? "success" : "neutral"} dot>
                  {r.status}
                </Badge>
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </div>
  ),
};
