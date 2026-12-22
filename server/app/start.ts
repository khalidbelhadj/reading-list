import {
  createCsrfMiddleware,
  createMiddleware,
  createStart,
} from "@tanstack/react-start";

// Server functions are same-origin RPC endpoints — reject cross-site calls.
// (Providing our own requestMiddleware replaces Start's built-in default, so
// the CSRF middleware must be listed explicitly.)
const csrfMiddleware = createCsrfMiddleware({
  filter: (ctx) => ctx.handlerType === "serverFn",
});

// CORS and auth for /api/*, session refresh + login redirect for pages,
// per-request CSP nonce, static security headers (lib/request-guard.ts). The implementation is dynamically
// imported so supabase/env code never enters the client bundle.
const requestGuard = createMiddleware({ type: "request" }).server(
  async ({ request, pathname, next, handlerType }) => {
    const { guardRequest } = await import("@/lib/request-guard");
    return guardRequest({ request, pathname, handlerType, next });
  },
);

export const startInstance = createStart(() => ({
  // Page components render in the browser; the routes that need data on
  // first load (login, consent, the signed-in page) opt into "data-only".
  defaultSsr: false,
  requestMiddleware: [csrfMiddleware, requestGuard],
}));
