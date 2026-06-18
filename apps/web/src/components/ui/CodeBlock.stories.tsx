import type { Meta, StoryObj } from "@storybook/react-vite";
import { CodeBlock } from "./CodeBlock";

const meta = {
  title: "Components/CodeBlock",
  component: CodeBlock,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof CodeBlock>;

export default meta;
type Story = StoryObj<typeof meta>;

const dockerCompose = `services:
  immich:
    image: ghcr.io/immich-app/immich-server:v1.120.2
    environment:
      - DATABASE_URL=postgres://flux:***@db:5432/immich
    ports:
      - "2283:2283"
    volumes:
      - uploads:/usr/src/app/upload`;

export const Default: Story = {
  args: {
    code: 'curl https://api.fluxvale.app/v1/pods/my-immich/logs -H "Authorization: Bearer $TOKEN"',
    filename: "request.sh",
  },
};

export const WithLineNumbers: Story = {
  args: {
    code: dockerCompose,
    filename: "docker-compose.yml",
    showLineNumbers: true,
  },
};

export const NoHeader: Story = {
  args: {
    code: "kubectl get pods --watch",
    copyable: false,
    showLineNumbers: false,
  },
};

export const Plain: Story = {
  args: {
    code: "git push origin main",
    language: "bash",
  },
};
