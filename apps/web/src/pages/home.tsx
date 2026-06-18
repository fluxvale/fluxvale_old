import { Link } from "react-router-dom";
import { Logo } from "@/components/ui/Logo";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";

const FEATURES = [
  {
    icon: "lightning" as const,
    title: "Deploy in seconds",
    description:
      "Push your code and we handle the rest. No Dockerfiles to write, no YAML to tweak.",
  },
  {
    icon: "package" as const,
    title: "Container-native",
    description:
      "Every app runs in an isolated container on Kubernetes. Secure, scalable, predictable.",
  },
  {
    icon: "time" as const,
    title: "Always on",
    description:
      "Automatic health checks, restarts, and scaling keep your apps running around the clock.",
  },
];

export function HomePage() {
  return (
    <div className="min-h-screen bg-surface flex flex-col">
      <header className="border-b border-border">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <Logo />
          <Link
            to="/login"
            className="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-primary hover:text-primary-hover transition-colors"
          >
            <Icon name="log-in" className="w-4 h-4" aria-hidden="true" />
            Sign in
          </Link>
        </div>
      </header>

      <main className="flex-1">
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
            <Link
              to="/login"
              className="inline-flex items-center gap-2 px-6 py-3 bg-primary hover:bg-primary-hover text-on-primary font-medium rounded-lg transition-colors"
            >
              Get started
              <Icon name="chevron-right" className="w-4 h-4" aria-hidden="true" />
            </Link>
            <a
              href="https://github.com/FluxVale/fluxvale"
              className="inline-flex items-center gap-2 px-6 py-3 bg-surface-sunken hover:bg-surface-strong text-content-muted font-medium rounded-lg transition-colors"
            >
              Learn more
            </a>
          </div>
        </section>

        <section className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 pb-20 sm:pb-28">
          <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
            {FEATURES.map((feature) => (
              <div
                key={feature.title}
                className="p-6 rounded-xl border border-border hover:border-primary hover:shadow-sm transition-all"
              >
                <div className="w-10 h-10 bg-primary-muted rounded-lg flex items-center justify-center mb-4">
                  <Icon name={feature.icon} className="w-5 h-5 text-primary" aria-hidden="true" />
                </div>
                <h2 className="text-lg font-semibold text-content mb-2">{feature.title}</h2>
                <p className="text-content-muted">{feature.description}</p>
              </div>
            ))}
          </div>
        </section>
      </main>

      <footer className="border-t border-border">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 py-8 flex flex-col sm:flex-row items-center justify-between gap-4">
          <Logo />
          <p className="text-sm text-content-muted">
            &copy; {new Date().getFullYear()} FluxVale. All rights reserved.
          </p>
        </div>
      </footer>
    </div>
  );
}
