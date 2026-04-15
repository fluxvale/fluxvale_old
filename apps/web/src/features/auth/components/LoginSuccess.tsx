import { Icon } from "@/components/ui/Icon";
import { AuthLayout } from "./AuthLayout";

export function LoginSuccess() {
  return (
    <AuthLayout title="Check your email">
      <div className="text-center">
        <div className="w-16 h-16 bg-green-100 rounded-full flex items-center justify-center mx-auto mb-4">
          <Icon name="check-circle" className="w-8 h-8 text-green-600" />
        </div>
        <p className="text-gray-700 mb-4">
          We&apos;ve sent a magic link to your email. Click the link to sign in.
        </p>
        {import.meta.env.DEV && (
          <p className="text-sm text-gray-500">
            (In development, check your Phoenix console for the magic link URL)
          </p>
        )}
      </div>
    </AuthLayout>
  );
}
