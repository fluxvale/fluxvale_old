import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useId, useState, useEffect, useCallback } from "react";
import { useRequestMagicLink } from "@/api/hooks";
import { Icon } from "@/components/ui/Icon";
import { AuthLayout } from "./AuthLayout";

const loginSchema = z.object({
  email: z.string().email("Please enter a valid email address"),
});

const COOLDOWN_SECONDS = 30;

type LoginFormData = z.infer<typeof loginSchema>;

interface LoginFormProps {
  onSuccess?: () => void;
}

export function LoginForm({ onSuccess }: LoginFormProps) {
  const { mutate: requestMagicLink, isPending, error } = useRequestMagicLink();
  const [cooldownEndTime, setCooldownEndTime] = useState<number | null>(null);
  const [cooldownRemaining, setCooldownRemaining] = useState(0);
  const emailId = useId();

  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<LoginFormData>({
    resolver: zodResolver(loginSchema),
  });

  // Countdown timer for cooldown - single interval that calculates from end time
  useEffect(() => {
    if (!cooldownEndTime) return;

    // Calculate initial remaining time
    const updateRemaining = () => {
      const remaining = Math.ceil((cooldownEndTime - Date.now()) / 1000);
      if (remaining <= 0) {
        setCooldownRemaining(0);
        setCooldownEndTime(null);
      } else {
        setCooldownRemaining(remaining);
      }
    };

    // Update immediately and then every second
    updateRemaining();
    const timer = setInterval(updateRemaining, 1000);

    return () => clearInterval(timer);
  }, [cooldownEndTime]);

  const onSubmit = useCallback(
    (data: LoginFormData) => {
      requestMagicLink(data.email, {
        onSuccess: () => {
          setCooldownEndTime(Date.now() + COOLDOWN_SECONDS * 1000);
          onSuccess?.();
        },
      });
    },
    [requestMagicLink, onSuccess]
  );

  return (
    <AuthLayout title="Sign in" subtitle="Enter your email to continue">
      <form onSubmit={handleSubmit(onSubmit)} className="space-y-6">
        <div>
          <label htmlFor={emailId} className="block text-sm font-medium text-gray-700 mb-2">
            Email address
          </label>
          <input
            {...register("email")}
            type="email"
            id={emailId}
            autoComplete="email"
            placeholder="you@company.com"
            maxLength={254}
            disabled={isPending || cooldownRemaining > 0}
            className="w-full px-4 py-3 rounded-lg border border-gray-300 bg-white text-gray-900 placeholder-gray-400 focus:border-indigo-500 focus:ring-2 focus:ring-indigo-200 outline-none transition-all disabled:opacity-50 disabled:cursor-not-allowed"
          />
          {errors.email && (
            <p className="mt-2 text-sm text-red-600 flex items-center gap-1">
              <Icon name="exclamation-circle" className="w-4 h-4" />
              {errors.email.message}
            </p>
          )}
        </div>

        {error && (
          <div className="p-4 bg-red-50 border border-red-100 rounded-lg">
            <p className="text-sm text-red-600 flex items-center gap-2">
              <Icon name="exclamation-circle" className="w-4 h-4" />
              {error instanceof Error ? error.message : "An error occurred"}
            </p>
          </div>
        )}

        <button
          type="submit"
          disabled={isPending || cooldownRemaining > 0}
          className="w-full flex justify-center items-center gap-2 py-3 px-4 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {isPending ? (
            <>
              <Icon name="spinner" className="animate-spin h-5 w-5" />
              Sending...
            </>
          ) : cooldownRemaining > 0 ? (
            <>
              <Icon name="time" className="h-5 w-5" />
              Resend in {cooldownRemaining}s
            </>
          ) : (
            <>
              Continue
              <Icon name="chevron-right" />
            </>
          )}
        </button>
      </form>
    </AuthLayout>
  );
}
