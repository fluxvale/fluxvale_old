import type { Meta, StoryObj } from "@storybook/react-vite";
import { AlertTriangle, CheckCircle2, Info, XCircle } from "lucide-react";
import { useState } from "react";

import { Alert } from "./Alert";
import { AppCatalogCard, type AppCatalogItem } from "./AppCatalogCard";
import { Avatar } from "./Avatar";
import { Badge } from "./Badge";
import { Breadcrumbs } from "./Breadcrumbs";
import { Button } from "./Button";
import { Card } from "./Card";
import { Checkbox } from "./Checkbox";
import { CodeBlock } from "./CodeBlock";
import { CopyField } from "./CopyField";
import { DeploymentStepper, type DeploymentStep } from "./DeploymentStepper";
import { DescriptionList } from "./DescriptionList";
import { EmptyState } from "./EmptyState";
import { Field, FieldControl, FieldHint, FieldLabel } from "./Field";
import { InlineError } from "./InlineError";
import { Input } from "./Input";
import { List, ListItem } from "./List";
import { LogViewer, type LogLine } from "./LogViewer";
import { Logo } from "./Logo";
import { Pagination } from "./Pagination";
import { PlanCard, type Plan } from "./PlanCard";
import { Progress } from "./Progress";
import { RadioGroup, RadioOption } from "./RadioGroup";
import { RegionPicker, type Region } from "./RegionPicker";
import { ResourceGauge } from "./ResourceGauge";
import { SegmentedControl, SegmentedControlItem } from "./SegmentedControl";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "./Select";
import { Sidebar, type NavItem, type NavGroup } from "./Sidebar";
import { Skeleton } from "./Skeleton";
import { Slider } from "./Slider";
import { StatCard } from "./StatCard";
import { Stepper, type StepperStep } from "./Stepper";
import { Switch } from "./Switch";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "./Tabs";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "./Table";
import { Textarea } from "./Textarea";
import { Tip, TooltipProvider } from "./Tooltip";
import { UsageMeter } from "./UsageMeter";

/**
 * Dark-mode coverage canvas.
 *
 * Toggle dark mode via the Storybook theme toolbar (sun/moon icon) and
 * every primitive on this canvas should adapt cleanly. Each section groups
 * related components so regressions are easy to spot at a glance.
 *
 * All components here are token-driven (`bg-surface`, `text-content`,
 * `border-border`, etc.) so they flip automatically via the `.dark`
 * token overrides in `src/index.css`. No per-component dark CSS needed.
 */
const meta = {
  title: "Theme/DarkMode",
  parameters: {
    layout: "fullscreen",
    docs: {
      description: {
        component:
          "All FluxVale primitives in one canvas. Use the theme toolbar to flip light/dark — everything should adapt cleanly because every component is token-driven.",
      },
    },
  },
  tags: ["autodocs"],
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

/* ------------------------------------------------------------------ */
/* Shared sample data                                                  */
/* ------------------------------------------------------------------ */

const sampleLogLines: LogLine[] = [
  { id: 1, timestamp: "12:04:01", level: "info", message: "Starting Immich v1.105.0…" },
  { id: 2, timestamp: "12:04:02", level: "info", message: "Database connection established" },
  {
    id: 3,
    timestamp: "12:04:04",
    level: "warn",
    message: "Redis cache not configured — using memory fallback",
  },
  {
    id: 4,
    timestamp: "12:04:08",
    level: "error",
    message: "Failed to connect to ML service on :3001",
  },
  { id: 5, timestamp: "12:04:09", level: "info", message: "Retrying in 5s (attempt 1/3)" },
];

const sampleRegions: Region[] = [
  { id: "us-east", label: "Virginia", tag: "US-East", city: "Virginia, USA", recommended: true },
  { id: "eu-west", label: "Frankfurt", tag: "EU-West", city: "Frankfurt, Germany" },
  { id: "ap-south", label: "Mumbai", tag: "AP-South", city: "Mumbai, India" },
];

const sampleApp: AppCatalogItem = {
  id: "vaultwarden",
  name: "Vaultwarden",
  category: "Security",
  description: "Unofficial Bitwarden-compatible server written in Rust.",
  stars: 27800,
  license: "AGPL-3.0",
  version: "1.32.0",
  installed: false,
};

const samplePlan: Plan = {
  id: "pro",
  name: "Pro",
  price: "$19",
  cadence: "/mo",
  description: "For power users running multiple apps.",
  featured: true,
  features: [
    { label: "8 GB RAM / 4 vCPU", included: true },
    { label: "Unlimited apps", included: true },
    { label: "Daily backups (30-day retention)", included: true },
    { label: "Custom domains + auto TLS", included: true },
    { label: "Priority email support", included: false },
  ],
};

const deploySteps: DeploymentStep[] = [
  { key: "pull", label: "Pulling image", status: "done" },
  { key: "config", label: "Applying config", status: "done" },
  { key: "start", label: "Starting container", status: "active" },
  { key: "health", label: "Health check", status: "pending" },
  { key: "live", label: "Live", status: "pending" },
];

const wizardSteps: StepperStep[] = [
  { key: "s1", label: "Pick app" },
  { key: "s2", label: "Configure" },
  { key: "s3", label: "Review" },
  { key: "s4", label: "Deploy" },
];

const sidebarGroups: NavGroup[] = [
  {
    label: "Overview",
    items: [
      { key: "dash", label: "Dashboard", href: "#", active: true },
      { key: "pods", label: "Pods", href: "#" },
    ],
  },
  {
    label: "Account",
    items: [
      { key: "billing", label: "Billing", href: "#" },
      { key: "settings", label: "Settings", href: "#" },
    ],
  },
];

/* ------------------------------------------------------------------ */
/* Layout helpers                                                      */
/* ------------------------------------------------------------------ */

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="space-y-4">
      <h2 className="text-xs font-semibold uppercase tracking-wider text-content-muted">{title}</h2>
      <div className="rounded-lg border border-border bg-surface p-6">{children}</div>
    </section>
  );
}

function Row({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="flex flex-col gap-1.5">
      <span className="text-xs font-medium text-content-subtle">{label}</span>
      <div className="flex flex-wrap items-center gap-3">{children}</div>
    </div>
  );
}

/* ------------------------------------------------------------------ */
/* Canvas                                                              */
/* ------------------------------------------------------------------ */

function DarkModeCanvas() {
  const [tab, setTab] = useState("overview");
  const [segment, setSegment] = useState("monthly");
  const [slider, setSlider] = useState<number[]>([40]);
  const [check, setCheck] = useState(true);
  const [radio, setRadio] = useState("option-a");
  const [sw, setSw] = useState(true);
  const [page, setPage] = useState(3);

  return (
    <div className="min-h-screen bg-surface p-8">
      <div className="mx-auto max-w-5xl space-y-8">
        <header className="space-y-2">
          <Logo size="lg" />
          <p className="text-sm text-content-muted">
            Toggle the theme toolbar (sun/moon icon above) to flip every section below.
          </p>
        </header>

        {/* ----------------------------------------------------------- */}
        <Section title="Buttons & Badges">
          <div className="space-y-4">
            <Row label="Variants">
              <Button variant="primary">Primary</Button>
              <Button variant="secondary">Secondary</Button>
              <Button variant="danger">Danger</Button>
              <Button variant="ghost">Ghost</Button>
              <Button variant="primary" disabled>
                Disabled
              </Button>
            </Row>
            <Row label="Sizes">
              <Button size="sm">Small</Button>
              <Button size="md">Medium</Button>
              <Button size="lg">Large</Button>
            </Row>
            <Row label="Badges">
              <Badge variant="neutral">Neutral</Badge>
              <Badge variant="primary" dot>
                Primary
              </Badge>
              <Badge variant="success" dot>
                Healthy
              </Badge>
              <Badge variant="warning" dot>
                Renewing
              </Badge>
              <Badge variant="danger" dot>
                Failed
              </Badge>
              <Badge variant="outline">Outline</Badge>
            </Row>
          </div>
        </Section>

        {/* ----------------------------------------------------------- */}
        <Section title="Form Controls">
          <div className="grid gap-5 md:grid-cols-2">
            <Field>
              <FieldLabel>Pod name</FieldLabel>
              <FieldControl>
                <Input placeholder="my-immich-pod" />
              </FieldControl>
              <FieldHint>Lowercase, hyphenated.</FieldHint>
            </Field>
            <div className="flex flex-col gap-1.5">
              <label className="text-sm font-medium text-content">Region</label>
              <Select>
                <SelectTrigger>
                  <SelectValue placeholder="Pick a region" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="us-east">US East — Virginia</SelectItem>
                  <SelectItem value="eu-west">EU West — Frankfurt</SelectItem>
                  <SelectItem value="ap-south">AP South — Mumbai</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <Field>
              <FieldLabel>Notes</FieldLabel>
              <FieldControl>
                <Textarea placeholder="Optional notes about this pod…" rows={2} />
              </FieldControl>
            </Field>
            <div className="flex flex-col gap-1.5">
              <label className="text-sm font-medium text-content">Memory limit (%)</label>
              <Slider value={slider} onValueChange={setSlider} />
            </div>
            <Row label="Checkbox">
              <label className="flex items-center gap-2 text-sm text-content">
                <Checkbox checked={check} onCheckedChange={(v) => setCheck(v === true)} />
                Enable daily backups
              </label>
            </Row>
            <Row label="Switch">
              <label className="flex items-center gap-2 text-sm text-content">
                <Switch checked={sw} onCheckedChange={setSw} />
                Public internet access
              </label>
            </Row>
            <Row label="Radio">
              <RadioGroup value={radio} onValueChange={setRadio}>
                <RadioOption value="option-a" label="Auto-update" />
                <RadioOption value="option-b" label="Manual only" />
              </RadioGroup>
            </Row>
            <Row label="Segmented">
              <SegmentedControl value={segment} onValueChange={(v) => v && setSegment(v)}>
                <SegmentedControlItem value="monthly">Monthly</SegmentedControlItem>
                <SegmentedControlItem value="yearly">Yearly (-20%)</SegmentedControlItem>
              </SegmentedControl>
            </Row>
          </div>
        </Section>

        {/* ----------------------------------------------------------- */}
        <Section title="Feedback">
          <div className="space-y-3">
            <Alert variant="info" title="Heads up" icon={<Info className="h-4 w-4 text-primary" />}>
              Your subscription renews on March 14.
            </Alert>
            <Alert
              variant="success"
              title="Deployed"
              icon={<CheckCircle2 className="h-4 w-4 text-success" />}
            >
              Vaultwarden is live at vaultwarden.fluxvale.app.
            </Alert>
            <Alert
              variant="warning"
              title="High CPU"
              icon={<AlertTriangle className="h-4 w-4 text-warning" />}
            >
              nextcloud-pod has been above 85% CPU for 10 minutes.
            </Alert>
            <Alert
              variant="danger"
              title="Backup failed"
              icon={<XCircle className="h-4 w-4 text-danger" />}
            >
              Last nightly backup failed: destination unreachable.
            </Alert>
            <div className="grid gap-3 pt-2 md:grid-cols-3">
              <Progress value={72} label="CPU" showValue />
              <Progress value={45} label="Memory" showValue />
              <Progress value={91} label="Disk" showValue />
            </div>
            <div className="grid gap-3 pt-2 md:grid-cols-2">
              <InlineError>Invalid domain format.</InlineError>
              <Skeleton className="h-8 w-full" />
            </div>
          </div>
        </Section>

        {/* ----------------------------------------------------------- */}
        <Section title="Data Display">
          <div className="space-y-5">
            <div className="grid gap-3 md:grid-cols-3">
              <StatCard
                label="Active pods"
                value="14"
                delta={{ value: "+2 this week", tone: "up" }}
              />
              <StatCard
                label="Monthly cost"
                value="$48"
                delta={{ value: "+$6 vs last mo", tone: "neutral" }}
              />
              <StatCard
                label="Uptime (30d)"
                value="99.98%"
                delta={{ value: "meets SLA", tone: "up" }}
              />
            </div>
            <Card>
              <div className="flex flex-col gap-3 p-6">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-semibold text-content">Recent pods</h3>
                  <Badge variant="neutral" size="sm">
                    Last 5
                  </Badge>
                </div>
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Name</TableHead>
                      <TableHead>App</TableHead>
                      <TableHead>Status</TableHead>
                      <TableHead>Region</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    <TableRow>
                      <TableCell className="font-medium">immich-prod</TableCell>
                      <TableCell>Immich</TableCell>
                      <TableCell>
                        <Badge variant="success" size="sm" dot>
                          Running
                        </Badge>
                      </TableCell>
                      <TableCell>us-east</TableCell>
                    </TableRow>
                    <TableRow>
                      <TableCell className="font-medium">nextcloud</TableCell>
                      <TableCell>NextCloud</TableCell>
                      <TableCell>
                        <Badge variant="warning" size="sm" dot>
                          Deploying
                        </Badge>
                      </TableCell>
                      <TableCell>eu-west</TableCell>
                    </TableRow>
                    <TableRow>
                      <TableCell className="font-medium">vaultwarden</TableCell>
                      <TableCell>Vaultwarden</TableCell>
                      <TableCell>
                        <Badge variant="success" size="sm" dot>
                          Running
                        </Badge>
                      </TableCell>
                      <TableCell>us-east</TableCell>
                    </TableRow>
                  </TableBody>
                </Table>
              </div>
            </Card>
            <div className="grid gap-3 md:grid-cols-2">
              <CodeBlock
                filename="docker-compose.yml"
                code={`services:\n  immich:\n    image: ghcr.io/immich-app/immich-server:latest\n    restart: unless-stopped`}
              />
              <LogViewer
                lines={sampleLogLines}
                className="h-64"
                onTogglePause={() => {}}
                onClear={() => {}}
              />
            </div>
            <DescriptionList
              items={[
                { term: "Image", description: "immich-server:1.105.0" },
                { term: "Region", description: "US East (Virginia)" },
                { term: "Plan", description: "Pro — 8GB / 4 vCPU" },
                { term: "Created", description: "Mar 8, 2026" },
              ]}
            />
            <List>
              <ListItem>Auto-renew TLS certs — Let's Encrypt, 30-day rotation</ListItem>
              <ListItem>Custom domain — immich.example.com</ListItem>
            </List>
            <EmptyState
              title="No backups yet"
              description="Schedule your first backup to enable point-in-time restore."
              action={
                <Button variant="secondary" size="sm">
                  Schedule backup
                </Button>
              }
            />
          </div>
        </Section>

        {/* ----------------------------------------------------------- */}
        <Section title="Navigation">
          <div className="space-y-5">
            <Tabs value={tab} onValueChange={setTab}>
              <TabsList>
                <TabsTrigger value="overview">Overview</TabsTrigger>
                <TabsTrigger value="logs">Logs</TabsTrigger>
                <TabsTrigger value="backups">Backups</TabsTrigger>
              </TabsList>
              <TabsContent value="overview" className="text-sm text-content-muted pt-3">
                Overview tab content.
              </TabsContent>
              <TabsContent value="logs" className="text-sm text-content-muted pt-3">
                Logs tab content.
              </TabsContent>
              <TabsContent value="backups" className="text-sm text-content-muted pt-3">
                Backups tab content.
              </TabsContent>
            </Tabs>
            <Breadcrumbs
              items={[
                { label: "Pods", href: "#" },
                { label: "immich-prod", href: "#" },
                { label: "Settings" },
              ]}
            />
            <Pagination currentPage={page} totalPages={8} onPageChange={setPage} />
            <div className="grid gap-4 md:grid-cols-2">
              <Stepper currentStep={2} steps={wizardSteps} />
              <div className="flex items-start gap-2 pt-1">
                <Tip content="Click any component to see its focus ring.">
                  <span className="cursor-help border-b border-dashed border-content-subtle text-sm text-content-muted">
                    Hover me for a tooltip
                  </span>
                </Tip>
              </div>
            </div>
          </div>
        </Section>

        {/* ----------------------------------------------------------- */}
        <Section title="FluxVale-Domain">
          <div className="space-y-5">
            <div className="grid gap-6 md:grid-cols-3">
              <ResourceGauge value={0.42} label="CPU" detail="1.7 / 4 cores" />
              <ResourceGauge value={0.78} label="Memory" detail="6.2 / 8 GB" tone="warning" />
              <ResourceGauge value={0.94} label="Disk" detail="47 / 50 GB" tone="danger" />
            </div>
            <div className="grid gap-3 md:grid-cols-2">
              <UsageMeter
                label="Bandwidth"
                value={620}
                max={1000}
                detail="620 GB / 1 TB"
                format="fraction"
              />
              <UsageMeter label="Requests" value={31} detail="3.1M / 10M" tone="success" />
            </div>
            <RegionPicker regions={sampleRegions} value="us-east" onChange={() => {}} />
            <DeploymentStepper steps={deploySteps} title="Deploying vaultwarden…" />
            <CopyField label="Pod URL" value="https://immich-prod.fluxvale.app" />
            <div className="grid gap-4 md:grid-cols-2">
              <AppCatalogCard app={sampleApp} onInstall={() => {}} />
              <PlanCard plan={samplePlan} onSelect={() => {}} />
            </div>
            <div className="pt-2">
              <Avatar name="FluxVale Org" size="lg" />
            </div>
          </div>
        </Section>

        {/* ----------------------------------------------------------- */}
        <Section title="Sidebar (full bleed)">
          <div className="-m-6 h-80 overflow-hidden rounded-b-lg">
            <Sidebar
              groups={sidebarGroups}
              renderItem={(item: NavItem) => (
                <a
                  key={item.key}
                  href={item.href ?? "#"}
                  className={`block rounded-md px-3 py-2 text-sm ${item.active ? "bg-primary-muted text-primary-active font-medium" : "text-content-muted hover:bg-surface-sunken"}`}
                >
                  {item.label}
                </a>
              )}
            />
          </div>
        </Section>

        <footer className="pt-4 text-center text-xs text-content-subtle">
          Toggle dark mode via the toolbar above. Every section above is token-driven — no
          per-component dark CSS required.
        </footer>
      </div>
    </div>
  );
}

export const AllPrimitives: Story = {
  render: () => (
    <TooltipProvider>
      <DarkModeCanvas />
    </TooltipProvider>
  ),
};
