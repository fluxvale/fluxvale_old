import type { Meta, StoryObj } from "@storybook/react-vite";
import { Field, FieldControl, FieldError, FieldHint, FieldLabel } from "./Field";
import { Fieldset, FieldsetRow } from "./Fieldset";
import { Input } from "./Input";
import { Label } from "./Label";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "./Select";

const meta = {
  title: "Components/Field & Label",
  parameters: { layout: "centered" },
  tags: ["autodocs"],
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

export const LabelBasic: Story = {
  render: () => (
    <div className="flex flex-col gap-1.5">
      <Label htmlFor="lbl-demo">Pod name</Label>
      <Input id="lbl-demo" placeholder="my-immich" />
    </div>
  ),
};

export const FieldWithHint: Story = {
  render: () => (
    <Field className="w-80">
      <FieldLabel required>Subdomain</FieldLabel>
      <FieldControl>
        <Input placeholder="my-immich" />
      </FieldControl>
      <FieldHint>
        Will be available at <code className="text-content">my-immich.fluxvale.app</code>
      </FieldHint>
    </Field>
  ),
};

export const FieldWithError: Story = {
  render: () => (
    <Field className="w-80">
      <FieldLabel>Hostname</FieldLabel>
      <FieldControl>
        <Input defaultValue="invalid host!" aria-invalid />
      </FieldControl>
      <FieldError>Hostnames may only contain letters, numbers, and hyphens.</FieldError>
    </Field>
  ),
};

export const FieldsetGrouped: Story = {
  render: () => (
    <Fieldset
      className="w-[640px]"
      legend="Resource limits"
      description="Caps applied per pod. Higher limits cost more."
    >
      <FieldsetRow>
        <Field>
          <FieldLabel>CPU (cores)</FieldLabel>
          <FieldControl>
            <Input type="number" defaultValue={2} min={0.5} step={0.5} />
          </FieldControl>
        </Field>
        <Field>
          <FieldLabel>RAM (GB)</FieldLabel>
          <FieldControl>
            <Input type="number" defaultValue={4} min={1} step={1} />
          </FieldControl>
        </Field>
      </FieldsetRow>
      <Field>
        <FieldLabel>Region</FieldLabel>
        <Select defaultValue="us-east">
          <SelectTrigger>
            <SelectValue placeholder="Choose region" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="us-east">US East (Virginia)</SelectItem>
            <SelectItem value="eu-west">EU West (Ireland)</SelectItem>
          </SelectContent>
        </Select>
      </Field>
    </Fieldset>
  ),
};
