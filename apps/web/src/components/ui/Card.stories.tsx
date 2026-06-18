import type { Meta, StoryObj } from "@storybook/react-vite";
import { Card, CardContent, CardDescription, CardFooter, CardHeader, CardTitle } from "./Card";
import { Badge } from "./Badge";
import { Button } from "./Button";

const meta = {
  title: "Components/Card",
  component: Card,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Card>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Simple: Story = {
  render: () => (
    <Card className="w-96">
      <CardHeader>
        <CardTitle>Immich</CardTitle>
        <CardDescription>Self-hosted photo and video backup.</CardDescription>
      </CardHeader>
      <CardContent>
        <Badge variant="success" dot>
          Running
        </Badge>
      </CardContent>
      <CardFooter className="justify-end gap-2">
        <Button variant="ghost" size="sm">
          Configure
        </Button>
        <Button size="sm">Open</Button>
      </CardFooter>
    </Card>
  ),
};
