import type { ReactNode } from "react";
import type { Meta, StoryObj } from "@storybook/react-vite";

const meta = {
  title: "Foundation/Design Tokens",
  parameters: {
    layout: "padded",
    docs: {
      description: {
        component:
          "FluxVale's two-tier design token system. Brand tokens are static; semantic tokens adapt to light/dark themes. Components should only use semantic utilities.",
      },
    },
  },
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

interface TokenRow {
  name: string;
  value: string;
  className: string;
}

const brandColors: TokenRow[] = [
  { name: "brand-50", value: "oklch(97% .02 70)", className: "bg-brand-50" },
  { name: "brand-100", value: "oklch(95% .045 68)", className: "bg-brand-100" },
  { name: "brand-200", value: "oklch(90% .08 65)", className: "bg-brand-200" },
  { name: "brand-300", value: "oklch(84% .12 60)", className: "bg-brand-300" },
  { name: "brand-400", value: "oklch(78% .15 58)", className: "bg-brand-400" },
  { name: "brand-500", value: "oklch(72% .17 55)", className: "bg-brand-500" },
  { name: "brand-600", value: "oklch(60% .17 50)", className: "bg-brand-600" },
  { name: "brand-700", value: "oklch(52% .15 48)", className: "bg-brand-700" },
  { name: "brand-800", value: "oklch(42% .11 47)", className: "bg-brand-800" },
  { name: "brand-900", value: "oklch(32% .07 48)", className: "bg-brand-900" },
];

const semanticColors: TokenRow[] = [
  { name: "primary", value: "var(--primary)", className: "bg-primary" },
  { name: "primary-hover", value: "var(--primary-hover)", className: "bg-primary-hover" },
  { name: "primary-active", value: "var(--primary-active)", className: "bg-primary-active" },
  { name: "primary-muted", value: "var(--primary-muted)", className: "bg-primary-muted" },
  { name: "accent", value: "var(--accent)", className: "bg-accent" },
  { name: "accent-secondary", value: "var(--accent-secondary)", className: "bg-accent-secondary" },
  { name: "surface", value: "var(--surface)", className: "bg-surface" },
  { name: "surface-raised", value: "var(--surface-raised)", className: "bg-surface-raised" },
  { name: "surface-sunken", value: "var(--surface-sunken)", className: "bg-surface-sunken" },
  { name: "success", value: "var(--success)", className: "bg-success" },
  { name: "warning", value: "var(--warning)", className: "bg-warning" },
  { name: "danger", value: "var(--danger)", className: "bg-danger" },
  { name: "danger-hover", value: "var(--danger-hover)", className: "bg-danger-hover" },
];

const textColors: TokenRow[] = [
  { name: "content", value: "var(--content)", className: "text-content" },
  { name: "content-muted", value: "var(--content-muted)", className: "text-content-muted" },
  { name: "content-subtle", value: "var(--content-subtle)", className: "text-content-subtle" },
  { name: "on-primary", value: "var(--on-primary)", className: "text-on-primary" },
];

const borderColors: TokenRow[] = [
  { name: "border", value: "var(--border)", className: "border-border" },
  { name: "border-strong", value: "var(--border-strong)", className: "border-border-strong" },
];

const ringColors: TokenRow[] = [{ name: "ring", value: "var(--ring)", className: "bg-ring" }];

const typeScale = [
  { className: "text-xs", label: "xs", size: "0.75rem (12px)", weight: "400" },
  { className: "text-sm", label: "sm", size: "0.875rem (14px)", weight: "400" },
  { className: "text-base", label: "base", size: "1rem (16px)", weight: "400" },
  { className: "text-lg", label: "lg", size: "1.125rem (18px)", weight: "500" },
  { className: "text-xl", label: "xl", size: "1.25rem (20px)", weight: "600" },
  { className: "text-2xl", label: "2xl", size: "1.5rem (24px)", weight: "600" },
  { className: "text-3xl", label: "3xl", size: "1.875rem (30px)", weight: "700" },
  { className: "text-4xl", label: "4xl", size: "2.25rem (36px)", weight: "700" },
];

const spacingScale = [0, 1, 2, 3, 4, 6, 8, 12, 16];

const radiusScale = [
  { name: "rounded-sm", value: "0.125rem" },
  { name: "rounded", value: "0.25rem" },
  { name: "rounded-md", value: "0.375rem" },
  { name: "rounded-lg", value: "0.5rem" },
  { name: "rounded-xl", value: "0.75rem" },
  { name: "rounded-2xl", value: "1rem" },
  { name: "rounded-full", value: "9999px" },
];

function Swatch({ name, value, className }: TokenRow) {
  return (
    <div className="flex items-center gap-3">
      <div
        className={`${className} h-12 w-12 shrink-0 rounded-lg border border-border`}
        aria-hidden
      />
      <div>
        <div className="text-sm font-medium text-content">{name}</div>
        <div className="text-xs text-content-muted">{value}</div>
      </div>
    </div>
  );
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="mb-10">
      <h2 className="mb-4 text-xl font-semibold text-content">{title}</h2>
      {children}
    </section>
  );
}

export const ColorPalette: Story = {
  render: () => (
    <div>
      <Section title="Brand Tokens">
        <p className="mb-4 text-sm text-content-muted">
          Static source-of-truth colors. Do not reference directly in components.
        </p>
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3 lg:grid-cols-4">
          {brandColors.map((c) => (
            <Swatch key={c.name} {...c} />
          ))}
        </div>
      </Section>

      <Section title="Semantic Colors — Surface & Actions">
        <p className="mb-4 text-sm text-content-muted">
          Theme-aware. These are what components should use. Toggle dark mode in the toolbar to see
          them adapt.
        </p>
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3 lg:grid-cols-4">
          {semanticColors.map((c) => (
            <Swatch key={c.name} {...c} />
          ))}
        </div>
      </Section>

      <Section title="Text Colors">
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3 lg:grid-cols-4">
          {textColors.map((c) => (
            <div key={c.name} className="flex items-center gap-3">
              <div className="flex h-12 w-12 shrink-0 items-center justify-center rounded-lg bg-primary">
                <span className={`${c.className} text-sm font-medium`}>Aa</span>
              </div>
              <div>
                <div className="text-sm font-medium text-content">{c.name}</div>
                <div className="text-xs text-content-muted">{c.value}</div>
              </div>
            </div>
          ))}
        </div>
      </Section>

      <Section title="Borders & Ring">
        <div className="grid grid-cols-2 gap-4 md:grid-cols-3 lg:grid-cols-4">
          {borderColors.map((c) => (
            <div key={c.name} className="flex items-center gap-3">
              <div
                className={`h-12 w-12 shrink-0 rounded-lg border-4 bg-surface ${c.className}`}
                aria-hidden
              />
              <div>
                <div className="text-sm font-medium text-content">{c.name}</div>
                <div className="text-xs text-content-muted">{c.value}</div>
              </div>
            </div>
          ))}
          {ringColors.map((c) => (
            <Swatch key={c.name} {...c} />
          ))}
        </div>
      </Section>

      <Section title="Brand Gradient">
        <p className="mb-4 text-sm text-content-muted">
          Reserved for hero/marketing surfaces only. Do not use for buttons or data UI.
        </p>
        <div className="h-24 w-full rounded-xl bg-brand-gradient" />
      </Section>
    </div>
  ),
};

export const Typography: Story = {
  render: () => (
    <div>
      <Section title="Type Scale (Inter)">
        <div className="space-y-3">
          {typeScale.map((t) => (
            <div key={t.label} className="flex items-baseline gap-6">
              <span className="w-16 shrink-0 text-xs font-medium text-content-muted">
                {t.label}
              </span>
              <span className={`${t.className} font-medium text-content`}>
                FluxVale — effortless self-hosting
              </span>
              <span className="ml-auto hidden text-xs text-content-muted md:inline">
                {t.size} / weight {t.weight}
              </span>
            </div>
          ))}
        </div>
      </Section>
    </div>
  ),
};

export const SpacingAndRadius: Story = {
  render: () => (
    <div>
      <Section title="Spacing Scale">
        <div className="space-y-2">
          {spacingScale.map((s) => (
            <div key={s} className="flex items-center gap-3">
              <span className="w-12 shrink-0 text-xs font-medium text-content-muted">{s}</span>
              <div className="h-6 bg-primary" style={{ width: `${s * 0.25}rem` }} aria-hidden />
            </div>
          ))}
        </div>
      </Section>

      <Section title="Border Radius Scale">
        <div className="flex flex-wrap gap-4">
          {radiusScale.map((r) => (
            <div key={r.name} className="text-center">
              <div className={`${r.name} mb-2 h-16 w-16 bg-primary`} aria-hidden />
              <div className="text-xs font-medium text-content">{r.name}</div>
              <div className="text-xs text-content-muted">{r.value}</div>
            </div>
          ))}
        </div>
      </Section>
    </div>
  ),
};
