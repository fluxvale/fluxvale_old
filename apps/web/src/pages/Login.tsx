import { useState } from "react";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useRequestMagicLink } from "../api/hooks";
import { AuthLayout } from "../components/layout/AuthLayout";

const loginSchema = z.object({
  email: z.string().email("Please enter a valid email"),
});

type LoginForm = z.infer<typeof loginSchema>;

export function LoginPage() {
  const [submitted, setSubmitted] = useState(false);
  const { mutate: requestMagicLink, isPending, error } = useRequestMagicLink();

  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<LoginForm>({
    resolver: zodResolver(loginSchema),
  });

  const onSubmit = (data: LoginForm) => {
    requestMagicLink(data.email, {
      onSuccess: () => setSubmitted(true),
    });
  };

  if (submitted) {
    return (
      <AuthLayout title="Check your email">
        <p className="text-gray-600">
          We&apos;ve sent a magic link to your email. Click the link to sign in.
        </p>
        <p className="mt-4 text-sm text-gray-500">
          (In development, check your Phoenix console for the magic link URL)
        </p>
      </AuthLayout>
    );
  }

  return (
    <AuthLayout title="Sign in to FluxVale" subtitle="Enter your email to receive a magic link">
      <form onSubmit={handleSubmit(onSubmit)} className="space-y-4">
        <div>
          <label htmlFor="email" className="block text-sm font-medium text-gray-700">
            Email
          </label>
          <input
            {...register("email")}
            type="email"
            id="email"
            className="mt-1 block w-full rounded-md border-gray-300 shadow-sm focus:border-indigo-500 focus:ring-indigo-500"
            placeholder="you@example.com"
            disabled={isPending}
          />
          {errors.email && <p className="mt-1 text-sm text-red-600">{errors.email.message}</p>}
        </div>

        {error && (
          <p className="text-sm text-red-600">
            {error instanceof Error ? error.message : "An error occurred"}
          </p>
        )}

        <button
          type="submit"
          disabled={isPending}
          className="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 disabled:opacity-50"
        >
          {isPending ? "Sending..." : "Send Magic Link"}
        </button>
      </form>
    </AuthLayout>
  );
}
