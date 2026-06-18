import { Link } from "react-router-dom";
import { ChevronRight, Clock, LogIn, Package, Zap } from "lucide-react";
import { Logo } from "@/components/ui/Logo";
import { Button } from "@/components/ui/Button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/Card";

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

export function HomePage() {
  return (
    <div className="min-h-screen bg-surface flex flex-col">
      <header className="border-b border-border">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <Logo />
          <Button variant="ghost" size="sm" asChild>
            <Link to="/login">
              <LogIn className="w-4 h-4" aria-hidden="true" />
              Sign in
            </Link>
          </Button>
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
            <Button size="lg" asChild>
              <Link to="/login">
                Get started
                <ChevronRight className="w-4 h-4" aria-hidden="true" />
              </Link>
            </Button>
            <Button variant="secondary" size="lg" asChild>
              <a href="https://github.com/FluxVale/fluxvale" rel="noreferrer" target="_blank">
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
