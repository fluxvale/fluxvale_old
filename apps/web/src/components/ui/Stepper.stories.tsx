import type { Meta, StoryObj } from "@storybook/react-vite";
import { Stepper } from "./Stepper";

const meta = {
  title: "Components/Stepper",
  component: Stepper,
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta<typeof Stepper>;

export default meta;
type Story = StoryObj<typeof meta>;

const deploySteps = [
  { key: "pick", label: "Pick app", description: "Choose what to deploy" },
  { key: "config", label: "Configure", description: "Region, plan, domain" },
  { key: "review", label: "Review", description: "Confirm settings" },
  { key: "deploy", label: "Deploy", description: "Pulling image" },
];

export const Horizontal: Story = {
  args: {
    steps: deploySteps,
    currentStep: 1,
    className: "w-full max-w-2xl",
  },
};

export const FirstStep: Story = {
  args: {
    steps: deploySteps,
    currentStep: 0,
    className: "w-full max-w-2xl",
  },
};

export const LastStep: Story = {
  args: {
    steps: deploySteps,
    currentStep: 3,
    className: "w-full max-w-2xl",
  },
};

export const Vertical: Story = {
  args: {
    steps: deploySteps,
    currentStep: 1,
    orientation: "vertical" as const,
    className: "h-64",
  },
};

export const Completed: Story = {
  args: {
    steps: deploySteps,
    currentStep: 4,
    completedThrough: 4,
    className: "w-full max-w-2xl",
  },
};
