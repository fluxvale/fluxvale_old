import { useState } from "react";
import { LoginForm, LoginSuccess } from "@/features/auth";

export function LoginPage() {
  const [submitted, setSubmitted] = useState(false);

  if (submitted) {
    return <LoginSuccess />;
  }

  return <LoginForm onSuccess={() => setSubmitted(true)} />;
}
// Test comment
