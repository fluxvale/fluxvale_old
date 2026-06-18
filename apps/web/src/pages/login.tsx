import { useEffect, useRef, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { useMe } from "@/api/hooks";
import { api } from "@/api/client";
import { isDevAuth } from "@/api/auth-config";
import { Spinner } from "@/components/ui/Spinner";
import { AuthLayout } from "@/features/auth";
// eslint-disable-next-line no-restricted-imports -- deprecated; migrating to lucide-react (fluxvale-ma6)
import { Icon } from "@/components/ui/Icon";

const ERROR_MESSAGES: Record<string, string> = {
  auth_failed: "Authentication failed. Please try again.",
  session_expired: "Your session has expired. Please sign in again.",
};

export function LoginPage() {
  const { data: user, isLoading, isSuccess, refetch } = useMe();
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const [devLoginError, setDevLoginError] = useState(false);
  const devLoginAttemptedRef = useRef(false);

  const [capturedError] = useState(() => {
    const key = searchParams.get("error");
    if (key) {
      setSearchParams({}, { replace: true });
    }
    return key;
  });

  useEffect(() => {
    if (!isLoading && user) {
      navigate("/", { replace: true });
    }
  }, [user, isLoading, navigate]);

  useEffect(() => {
    if (isLoading || user || capturedError || !isSuccess) return;

    if (isDevAuth) {
      if (devLoginError || devLoginAttemptedRef.current) return;
      devLoginAttemptedRef.current = true;

      api.auth
        .devLogin()
        .then(() => refetch())
        .catch(() => {
          devLoginAttemptedRef.current = false;
          setDevLoginError(true);
        });
    } else {
      window.location.href = "/auth/user/authentik";
    }
  }, [isLoading, user, capturedError, isSuccess, devLoginError, refetch]);

  if (isLoading) {
    return (
      <div className="min-h-screen bg-surface-sunken flex items-center justify-center">
        <Spinner />
      </div>
    );
  }

  if (user) return null;

  if (!capturedError && !devLoginError) {
    return (
      <div className="min-h-screen bg-surface-sunken flex items-center justify-center">
        <Spinner />
      </div>
    );
  }

  return (
    <AuthLayout title="Sign in" subtitle="Welcome to FluxVale">
      <div className="mb-6 p-4 bg-danger-muted border border-border-danger rounded-lg">
        <p className="text-sm text-danger flex items-center gap-2">
          <Icon name="exclamation-circle" className="w-4 h-4 shrink-0" />
          {devLoginError
            ? "Dev login failed. Is the backend running?"
            : (ERROR_MESSAGES[capturedError] ?? "An error occurred. Please try again.")}
        </p>
      </div>
      {isDevAuth ? (
        <button
          type="button"
          onClick={() => {
            devLoginAttemptedRef.current = false;
            setDevLoginError(false);
          }}
          className="w-full flex justify-center items-center gap-2 py-3 px-4 bg-primary hover:bg-primary-hover text-on-primary font-medium rounded-lg transition-colors"
        >
          Try again
          <Icon name="chevron-right" />
        </button>
      ) : (
        <a
          href="/auth/user/authentik"
          className="w-full flex justify-center items-center gap-2 py-3 px-4 bg-primary hover:bg-primary-hover text-on-primary font-medium rounded-lg transition-colors"
        >
          Try again
          <Icon name="chevron-right" />
        </a>
      )}
    </AuthLayout>
  );
}
