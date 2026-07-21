import { Link } from "react-router-dom";
import { ChevronRight, Clock, HardDrive, Mail, MemoryStick, Package, Zap, Cpu } from "lucide-react";
import { Button } from "@/components/ui/Button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/Card";
import { PublicLayout } from "@/components/layout/PublicLayout";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

const FEATURES = [
  {
    icon: Zap,
    title: "Deploy in seconds",
    description:
      "Push your code and we handle the rest. No Dockerfiles to write, no YAML to tweak.",
  },
  {
    icon: Package,
    title: "Container-native",
    description:
      "Every app runs in an isolated container on Kubernetes. Secure, scalable, predictable.",
  },
  {
    icon: Clock,
    title: "Always on",
    description:
      "Automatic health checks, restarts, and scaling keep your apps running around the clock.",
  },
];

/**
 * Pay-as-you-go rates shown on the landing page.
 *
 * Source of truth: `apps/platform/config/config.exs:90` (`usage_rates`) and
 * `apps/platform/config/config.exs:87` (`welcome_credit_amount`). Update
 * there first, then mirror the human-formatted rates here. 1 credit = 1 USD
 * cent (bzf epic decision); the rates below are derived from the credit values:
 *   cpu:      60 credits / core-hr * $0.01 = $0.60
 *   ram:       3 credits / GB-hr   * $0.01 = $0.03
 *   storage:   1 credit  / GB-hr   * $0.01 = $0.01
 */
const PRICING = [
  {
    icon: Cpu,
    name: "CPU",
    rate: "$0.60",
    unit: "core · hour",
    description: "Billed only while your app is running.",
  },
  {
    icon: MemoryStick,
    name: "RAM",
    rate: "$0.03",
    unit: "GB · hour",
    description: "Per gigabyte of memory allocated to your app.",
  },
  {
    icon: HardDrive,
    name: "Storage",
    rate: "$0.01",
    unit: "GB · hour",
    description: "Persistent storage — billed even when your app is stopped.",
  },
];

const WELCOME_BONUS_USD = "$3";

export function HomePage() {
  return (
    <PublicLayout>
      <section className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-20 sm:py-28 text-center">
        <h1 className="text-4xl sm:text-5xl lg:text-6xl font-bold text-content tracking-tight">
          Ship your apps.
          <span className="block text-primary">Skip the infrastructure.</span>
        </h1>
        <p className="mt-6 text-lg sm:text-xl text-content-muted max-w-2xl mx-auto">
          FluxVale is a platform-as-a-service that lets you deploy containerized applications to
          Kubernetes without the operational overhead. Just push, and you&apos;re live.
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
          One credit equals one US cent. Pay only for what your apps actually consume &mdash; no
          plans, no tiers.
        </p>

        <div className="mt-12 max-w-2xl mx-auto rounded-lg bg-primary-muted border border-primary/20 p-6 text-center">
          <p className="text-lg font-semibold text-content">
            {WELCOME_BONUS_USD} in free credits when you sign up
          </p>
          <p className="mt-1 text-sm text-content-muted">
            Enough to run a small app for hours while you kick the tires. No credit card required to
            start.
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
                  <p className="mt-3 text-sm text-content-muted">{rate.description}</p>
                </CardContent>
              </Card>
            );
          })}
        </div>

        <p className="mt-12 text-center text-content-muted max-w-2xl mx-auto">
          Running a typical small app (1 CPU + 1 GB RAM + 1 GB storage) costs about{" "}
          <strong className="text-content">$0.64/hour</strong>. Stop it, and you only pay for
          storage &mdash; <strong className="text-content">$0.01/hour</strong>.
        </p>
      </section>

      <section className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-16 sm:py-20 text-center border-t border-border">
        <h2 className="text-3xl sm:text-4xl font-bold text-content tracking-tight">
          Ready to ship?
        </h2>
        <p className="mt-4 text-lg text-content-muted max-w-2xl mx-auto">
          Start with {WELCOME_BONUS_USD} in free credits. Questions? Email{" "}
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
      </section>
    </PublicLayout>
  );
}
