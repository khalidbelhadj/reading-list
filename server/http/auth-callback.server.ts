import { createClient } from "@/lib/supabase/server";
import { sanitizeRedirect } from "@/lib/url";

const redirect = (location: string) =>
  new Response(null, { status: 302, headers: { Location: location } });

// Google OAuth code exchange for the browser sign-in (the extension and the
// MCP consent page ride this cookie session). The native apps never come
// here: Supabase returns them straight to their own url scheme. The session
// cookies written by exchangeCodeForSession attach to the redirect response
// via the request-scoped cookie helpers in lib/supabase/server.
export async function handleAuthCallback(request: Request): Promise<Response> {
  const { searchParams, origin } = new URL(request.url);
  const code = searchParams.get("code");
  const next = sanitizeRedirect(searchParams.get("next"));

  if (code) {
    const supabase = await createClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) {
      return redirect(`${origin}${next}`);
    }
    console.error("Auth callback error:", error.message);
  }

  return redirect(`${origin}/login?error=auth`);
}
