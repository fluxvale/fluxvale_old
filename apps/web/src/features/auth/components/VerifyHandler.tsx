import { useEffect } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { useVerifyMagicLink } from "@/api/hooks";
import { Icon } from "@/components/ui/Icon";
import { AuthLayout } from "./AuthLayout";

export function VerifyHandler() {
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const { mutate: verify, isPending, isSuccess, error } = useVerifyMagicLink();

  const token = searchParams.get("token");

  useEffect(() => {
    if (!token) return;

    verify(token, {
      onSuccess: () => {
        navigate("/", { replace: true });
      },
    });
  }, [token, verify, navigate]);

  if (!token) {
    return (
      <AuthLayout title="Invalid Link">
        <div className="text-center">
          <div className="w-16 h-16 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <Icon name="x-circle" className="w-8 h-8 text-red-600" />
          </div>
          <p className="text-slate-600 mb-6">
            This link appears to be invalid or expired. Please request a new magic link.
          </p>
          <button
            onClick={() => navigate("/login")}
            className="w-full py-3 px-4 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
          >
            Go to Login
          </button>
        </div>
      </AuthLayout>
    );
  }

  if (isPending || isSuccess) {
    return (
      <AuthLayout title="Verifying...">
        <div className="text-center py-8">
          <div className="relative w-16 h-16 mx-auto mb-6">
            <div className="absolute inset-0 border-4 border-indigo-100 rounded-full" />
            <div className="absolute inset-0 border-4 border-indigo-600 rounded-full border-t-transparent animate-spin" />
          </div>
          <p className="text-slate-600">Verifying your magic link...</p>
        </div>
      </AuthLayout>
    );
  }

  if (error) {
    return (
      <AuthLayout title="Verification Failed">
        <div className="text-center">
          <div className="w-16 h-16 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <Icon name="exclamation-circle" className="w-8 h-8 text-red-600" />
          </div>
          <p className="text-slate-600 mb-6">
            {error instanceof Error ? error.message : "This magic link has expired or is invalid."}
          </p>
          <button
            onClick={() => navigate("/login")}
            className="w-full py-3 px-4 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg transition-colors"
          >
            Request New Link
          </button>
        </div>
      </AuthLayout>
    );
  }

  return null;
}
