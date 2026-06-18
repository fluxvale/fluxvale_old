import { useEffect, useRef, useState } from "react";
import { useNavigate, useSearchParams } from "react-router-dom";
import { AlertCircle, ChevronRight } from "lucide-react";
import { useMe } from "@/api/hooks";
import { api } from "@/api/client";
import { isDevAuth } from "@/api/auth-config";
import { Spinner } from "@/components/ui/Spinner";
import { Alert } from "@/components/ui/Alert";
import { Button } from "@/components/ui/Button";
import { AuthLayout } from "@/features/auth";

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
      <Alert variant="danger" className="mb-6" icon={<AlertCircle className="w-4 h-4" />}>
        {devLoginError
          ? "Dev login failed. Is the backend running?"
          : (ERROR_MESSAGES[capturedError] ?? "An error occurred. Please try again.")}
      </Alert>
      {isDevAuth ? (
        <Button
          type="button"
          className="w-full"
          onClick={() => {
            devLoginAttemptedRef.current = false;
            setDevLoginError(false);
          }}
        >
          Try again
          <ChevronRight className="w-4 h-4" aria-hidden="true" />
        </Button>
      ) : (
        <Button asChild className="w-full">
          <a href="/auth/user/authentik">
            Try again
            <ChevronRight className="w-4 h-4" aria-hidden="true" />
          </a>
        </Button>
      )}
    </AuthLayout>
  );
}
