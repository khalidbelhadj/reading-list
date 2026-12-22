import { createFileRoute } from "@tanstack/react-router";

// Google OAuth code-exchange callback for the browser sign-in.
export const Route = createFileRoute("/auth/callback")({
  server: {
    handlers: {
      GET: ({ request }) =>
        import("@/api/auth-callback.server").then((m) =>
          m.handleAuthCallback(request),
        ),
    },
  },
});
