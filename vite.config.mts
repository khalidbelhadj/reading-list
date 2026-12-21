import tailwindcss from "@tailwindcss/vite";
import { nitroV2Plugin } from "@tanstack/nitro-v2-vite-plugin";
import { tanstackStart } from "@tanstack/react-start/plugin/vite";
import viteReact from "@vitejs/plugin-react";
import { defineConfig } from "vite";
import tsconfigPaths from "vite-tsconfig-paths";

import { applyBackend } from "./scripts/profiles";

export default defineConfig(() => {
  // Server code (db client, Supabase auth) reads process.env.
  // In development the backend profile fills it (`bun run dev --env=…`,
  // local by default); a hosted build gets its variables from the platform
  // and has no profile files, so it is left alone.
  if (process.env.NEXT_PUBLIC_SUPABASE_URL === undefined) applyBackend();

  return {
    // Default to 3000 (the apps' local profile and the extension assume it);
    // honor PORT to pin another.
    server: { port: Number(process.env.PORT ?? 3000) },
    plugins: [
      tsconfigPaths(),
      tanstackStart({ srcDirectory: "app" }),
      // Deployment adapter: wraps the server build with nitro, which
      // auto-detects the platform — on Vercel it emits the Build Output API
      // layout (one serverless function + static assets); locally it emits a
      // runnable node server in .output/. Without this, `vite build` produces
      // a bare fetch handler Vercel doesn't know how to host (404s).
      nitroV2Plugin({
        // Pin the serverless function next to the Supabase DB (AWS eu-west-1)
        // — replaces the old Next.js `preferredRegion = "dub1"` export.
        vercel: { functions: { regions: ["dub1"] } },
      }),
      viteReact(),
      tailwindcss(),
    ],
    define: {
      // Client code reads these exact expressions; inline them at build time.
      // Server-only secrets keep flowing through process.env at runtime.
      "process.env.NEXT_PUBLIC_SUPABASE_URL": JSON.stringify(
        process.env.NEXT_PUBLIC_SUPABASE_URL ?? "",
      ),
      "process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY": JSON.stringify(
        process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "",
      ),
    },
  };
});
