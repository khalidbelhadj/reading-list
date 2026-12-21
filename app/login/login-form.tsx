import { type FormEvent, useCallback, useState } from "react";

import { Button } from "@/components/system/button";
import { Input } from "@/components/system/input";
import { Spinner } from "@/components/system/spinner";
import { createClient } from "@/lib/supabase/client";

const IS_LOCAL_BACKEND = /localhost|127\.0\.0\.1/.test(
  process.env.NEXT_PUBLIC_SUPABASE_URL ?? "",
);

export const LoginForm = ({
  error,
  redirectTo,
}: {
  error: boolean;
  redirectTo?: string;
}) => {
  const [isLoading, setIsLoading] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [emailError, setEmailError] = useState<string | null>(null);
  const [isEmailLoading, setIsEmailLoading] = useState(false);

  const handleEmailLogin = useCallback(
    async (event: FormEvent) => {
      event.preventDefault();
      setIsEmailLoading(true);
      setEmailError(null);
      const supabase = createClient();
      const { error } = await supabase.auth.signInWithPassword({
        email,
        password,
      });
      if (error) {
        setIsEmailLoading(false);
        setEmailError(error.message);
        return;
      }
      window.location.href = redirectTo ?? "/";
    },
    [email, password, redirectTo],
  );

  const handleGoogleLogin = useCallback(async () => {
    setIsLoading(true);
    setErrorMessage(null);
    try {
      const callback = new URL("/auth/callback", window.location.origin);
      if (redirectTo) callback.searchParams.set("next", redirectTo);
      const { error } = await createClient().auth.signInWithOAuth({
        provider: "google",
        options: { redirectTo: callback.toString() },
      });
      if (error) throw error;
    } catch (error) {
      setIsLoading(false);
      setErrorMessage(
        error instanceof Error ? error.message : "Could not start sign-in",
      );
    }
  }, [redirectTo]);

  return (
    <div className="flex w-full max-w-md flex-col items-start gap-4">
      <div className="flex flex-col gap-1">
        <h1 className="font-content text-lg">Sign in</h1>
        <p className="text-sm text-muted-foreground">
          Sign in to connect the browser extension or Claude to your reading
          list.
        </p>
      </div>
      <div className="flex w-full items-center gap-2">
        <Button
          variant="secondary"
          onClick={handleGoogleLogin}
          disabled={isLoading}
          className="w-full"
        >
          {isLoading ? (
            <Spinner className="size-3.5" />
          ) : (
            <img
              src="/google.svg"
              alt=""
              width={14}
              height={14}
              className="size-3.5"
            />
          )}
          Continue with Google
        </Button>
      </div>
      {IS_LOCAL_BACKEND && (
        <>
          <div className="flex w-full items-center gap-4 text-xs text-muted-foreground">
            <span className="h-px flex-1 bg-border" />
            <span>or log in with email</span>
            <span className="h-px flex-1 bg-border" />
          </div>
          <form
            onSubmit={handleEmailLogin}
            className="flex w-full flex-col gap-2"
          >
            <label className="flex flex-col gap-1 text-sm font-medium">
              Email (required)
              <Input
                type="email"
                autoComplete="email"
                placeholder="you@example.com"
                value={email}
                required
                onChange={(event) => setEmail(event.target.value)}
              />
            </label>
            <label className="flex flex-col gap-1 text-sm font-medium">
              Password
              <Input
                type="password"
                autoComplete="current-password"
                placeholder="Password"
                value={password}
                required
                onChange={(event) => setPassword(event.target.value)}
              />
            </label>
            <Button
              type="submit"
              variant="secondary"
              disabled={isEmailLoading || !email || !password}
              className="w-full"
            >
              {isEmailLoading ? <Spinner className="size-3.5" /> : "Continue"}
            </Button>
            {emailError && (
              <p className="text-xs text-destructive">{emailError}</p>
            )}
          </form>
        </>
      )}
      {(error || errorMessage) && (
        <p className="text-xs text-destructive">
          {errorMessage ?? "Authentication failed."}
        </p>
      )}
    </div>
  );
};
