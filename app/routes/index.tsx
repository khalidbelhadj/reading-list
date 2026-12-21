import { useMutation } from "@tanstack/react-query";
import { createFileRoute } from "@tanstack/react-router";
import { createServerFn } from "@tanstack/react-start";
import { useCallback } from "react";

import { logout } from "@/app/logout/actions";
import { Notice } from "@/components/notice";
import { Button } from "@/components/system/button";

const getAccountEmail = createServerFn({ method: "GET" }).handler(async () => {
  const { createClient } = await import("@/lib/supabase/server");
  const supabase = await createClient();
  const { data } = await supabase.auth.getClaims();
  return { email: data?.claims.email ?? null };
});

// Where a browser lands after signing in. The product is the Mac and iPhone
// apps; this server only signs in the browser extension and Claude.
const SignedIn = () => {
  const { email } = Route.useLoaderData();
  const signOutMutation = useMutation({
    mutationFn: () => logout("local"),
    onSuccess: () => {
      window.location.assign("/login");
    },
  });
  const handleSignOut = useCallback(
    () => signOutMutation.mutate(),
    [signOutMutation],
  );

  return (
    <Notice
      title={email ? `Signed in as ${email}` : "Signed in"}
      description="Reading List lives in the Mac and iPhone apps. The browser extension and Claude use this sign-in."
      action={
        <Button
          variant="ghost"
          disabled={signOutMutation.isPending}
          onClick={handleSignOut}
        >
          Sign out
        </Button>
      }
    />
  );
};

export const Route = createFileRoute("/")({
  ssr: "data-only",
  loader: () => getAccountEmail(),
  component: SignedIn,
});
