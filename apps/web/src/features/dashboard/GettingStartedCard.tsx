import { Icon } from "@/components/ui/Icon";

interface GettingStartedCardProps {
  email: string;
}

export function GettingStartedCard({ email }: GettingStartedCardProps) {
  return (
    <div className="bg-white rounded-xl border border-gray-200 p-8">
      <div className="flex items-start gap-4">
        <div className="p-3 bg-indigo-100 rounded-xl">
          <Icon name="package" className="w-6 h-6 text-indigo-600" />
        </div>
        <div className="flex-1">
          <h2 className="text-xl font-bold text-gray-900 mb-3">Get Started with FluxVale</h2>
          <p className="text-gray-700 mb-4 leading-relaxed">
            You&apos;re now signed in as{" "}
            <span className="font-semibold text-gray-900">{email}</span>. Your dashboard is ready
            for when you start deploying applications.
          </p>
          <button className="inline-flex items-center gap-2 px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors">
            <Icon name="plus" />
            Deploy Your First App
          </button>
        </div>
      </div>
    </div>
  );
}
