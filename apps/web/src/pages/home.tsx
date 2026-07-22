import { Link } from "react-router-dom";
import {
  ChevronRight,
  Cpu,
  HardDrive,
  Mail,
  MemoryStick,
  MousePointerClick,
  Scale,
  ShieldCheck,
} from "lucide-react";
import { Button } from "@/components/ui/Button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/Card";
import { PublicLayout } from "@/components/layout/PublicLayout";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

const FEATURES = [
  {
    icon: MousePointerClick,
    title: "1-click installs",
    description:
      "Browse the catalog, click install. No terminal, no Dockerfiles, no YAML. Your app runs on its own subdomain with HTTPS from day one.",
  },
  {
    icon: ShieldCheck,
    title: "Zero ops",
    description:
      "We handle updates, TLS, and uptime. You just log in and use the app. Stop babysitting servers.",
  },
  {
    icon: Scale,
    title: "Transparent pricing",
    description:
      "Per-second metering means you pay for exactly what each app uses. No 24/7 bundles, no flat-rate surprises.",
  },
];

/**
 * Pay-as-you-go rates shown on the landing page.
 *
 * Source of truth: `apps/platform/config/config.exs:90` (`usage_rates`) and
 * `apps/platform/config/config.exs:87` (`welcome_credit_amount`). Update
 * there first, then mirror the human-formatted rates here. 1 credit = 1 USD
 * cent (bzf epic decision); the rates below are derived from the credit values:
 *   cpu:      0.1 credits / core-hr * $0.01 = $0.001
 *   ram:      0.1 credits / GB-hr   * $0.01 = $0.001
 *   storage:  0.01 credits / GB-hr  * $0.01 = $0.0001
 *
 * Monthly figures assume a 730-hour month (24 × 365 / 12, the standard
 * amortization convention) and 24/7 operation.
 */
const PRICING = [
  {
    icon: Cpu,
    name: "CPU",
    rate: "$0.001",
    unit: "core · hour",
    monthly: "$0.73",
    monthlyUnit: "core · month",
  },
  {
    icon: MemoryStick,
    name: "RAM",
    rate: "$0.001",
    unit: "GB · hour",
    monthly: "$0.73",
    monthlyUnit: "GB · month",
  },
  {
    icon: HardDrive,
    name: "Storage",
    rate: "$0.0001",
    unit: "GB · hour",
    monthly: "$0.07",
    monthlyUnit: "GB · month",
  },
];

const WELCOME_BONUS_USD = "$3";
const TYPICAL_APP_MONTHLY_USD = "$2.92";

export function HomePage() {
  return (
    <PublicLayout>
      <section className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-20 sm:py-28 text-center">
        <h1 className="text-4xl sm:text-5xl lg:text-6xl font-bold text-content tracking-tight">
          Self-host your favorite apps.
          <span className="block text-primary">Without running a server.</span>
        </h1>
        <p className="mt-6 text-lg sm:text-xl text-content-muted max-w-2xl mx-auto">
          FluxVale runs the open-source apps you love &mdash; media servers, note-taking apps,
          password managers, and more &mdash; on managed infrastructure. Click install, and your app
          is live on its own subdomain with HTTPS in seconds.
        </p>
        <div className="mt-10 flex items-center justify-center gap-4">
          <Button size="lg" asChild>
            <Link to="/login">
              Get started
              <ChevronRight className="w-4 h-4" aria-hidden="true" />
            </Link>
          </Button>
          <Button variant="secondary" size="lg" asChild>
            <a href={BUSINESS_IDENTITY.githubUrl} rel="noreferrer" target="_blank">
              Learn more
            </a>
          </Button>
        </div>
      </section>

      <section className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 pb-20 sm:pb-28">
        <h2 className="sr-only">Features</h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
          {FEATURES.map((feature) => {
            const Icon = feature.icon;
            return (
              <Card
                key={feature.title}
                className="hover:border-primary hover:shadow-sm transition-all"
              >
                <CardHeader>
                  <div className="w-10 h-10 bg-primary-muted rounded-lg flex items-center justify-center mb-4">
                    <Icon className="w-5 h-5 text-primary" aria-hidden="true" />
                  </div>
                  <CardTitle>{feature.title}</CardTitle>
                </CardHeader>
                <CardContent>
                  <p className="text-content-muted">{feature.description}</p>
                </CardContent>
              </Card>
            );
          })}
        </div>
      </section>

      <section className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 pb-20 sm:pb-28">
        <h2 className="text-3xl sm:text-4xl font-bold text-content tracking-tight text-center">
          Simple, pay-as-you-go pricing
        </h2>
        <p className="mt-4 text-lg text-content-muted max-w-2xl mx-auto text-center">
          One credit equals one US cent. Pay only for what your apps actually use &mdash; no plans,
          no tiers.
        </p>

        <div className="mt-12 max-w-2xl mx-auto rounded-lg bg-primary-muted border border-primary/20 p-6 text-center">
          <p className="text-lg font-semibold text-content">
            {WELCOME_BONUS_USD} in free credits when you sign up
          </p>
          <p className="mt-1 text-sm text-content-muted">
            Enough to run a typical app for a month. No credit card required to start.
          </p>
        </div>

        <div className="mt-12 grid grid-cols-1 md:grid-cols-3 gap-8">
          {PRICING.map((rate) => {
            const Icon = rate.icon;
            return (
              <Card key={rate.name}>
                <CardHeader>
                  <div className="w-10 h-10 bg-primary-muted rounded-lg flex items-center justify-center mb-4">
                    <Icon className="w-5 h-5 text-primary" aria-hidden="true" />
                  </div>
                  <CardTitle>{rate.name}</CardTitle>
                </CardHeader>
                <CardContent>
                  <div className="mt-2">
                    <span className="text-3xl font-bold text-content">{rate.rate}</span>
                    <span className="text-sm text-content-muted ml-1">/ {rate.unit}</span>
                  </div>
                  <p className="mt-3 text-sm text-content-muted">
                    &asymp; {rate.monthly} / {rate.monthlyUnit} running 24/7
                  </p>
                </CardContent>
              </Card>
            );
          })}
        </div>

        <p className="mt-12 text-center text-content-muted max-w-2xl mx-auto">
          A typical small app (1 vCPU + 1 GB RAM + 20 GB storage) running 24/7 costs about{" "}
          <strong className="text-content">{TYPICAL_APP_MONTHLY_USD}/month</strong>. Billed hourly
          &mdash; pay only for what you use.
        </p>
      </section>

      <section className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-16 sm:py-20 text-center border-t border-border">
        <h2 className="text-3xl sm:text-4xl font-bold text-content tracking-tight">
          Ready to self-host?
        </h2>
        <p className="mt-4 text-lg text-content-muted max-w-2xl mx-auto">
          Start with {WELCOME_BONUS_USD} in free credits &mdash; that&apos;s a month of running a
          typical app. Questions? Email{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>{" "}
          or check out the code on{" "}
          <a
            href={BUSINESS_IDENTITY.githubUrl}
            className="text-primary hover:underline"
            target="_blank"
            rel="noreferrer"
          >
            GitHub
          </a>
          .
        </p>
        <div className="mt-10 flex items-center justify-center gap-4">
          <Button size="lg" asChild>
            <Link to="/login">
              Get started
              <ChevronRight className="w-4 h-4" aria-hidden="true" />
            </Link>
          </Button>
          <Button variant="secondary" size="lg" asChild>
            <a href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}>
              <Mail className="w-4 h-4" aria-hidden="true" />
              Email us
            </a>
          </Button>
        </div>
        {/* TODO(bzf.3): add Dodo Payments "powered by" badge here once integration ships */}
        {/* TODO(06h): advertise "stop and pay only for storage" once fluxvale-06h ships */}
      </section>
    </PublicLayout>
  );
}
