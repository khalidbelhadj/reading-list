# Local Supabase

Run the whole stack (Postgres + Auth + Realtime + Storage + Studio) locally
instead of against the hosted project. Auth uses a real email/password user — no
mock-user shim, no auth/RLS bypass.

## Prerequisites

- Docker running (OrbStack or Docker Desktop). `docker info` should succeed.
- The Supabase CLI is a dev dependency, so use `bunx supabase …`.

## One-time setup

```bash
bunx supabase start          # boots the local stack (first run pulls images)
bun run dev                  # the server; local is the default backend
bun run db:push              # create tables from db/schema.ts
bun run db:setup             # RLS, policies, grants, sync trigger, storage bucket
bun run db:setup-local       # create the confirmed dev user
SEED_USER_ID=<printed-id> bun run db:seed   # optional sample data
```

- `db:setup` runs `db/setup.sql` — the shared post-schema DDL (also used for
  prod). It now includes the private `note-images` storage bucket + owner
  policy.
- `db:setup-local` (scripts/setup-local-supabase.ts) creates a confirmed GoTrue
  user **dev@reading.local / devpassword123** (`DEV_USER` in
  `scripts/profiles.ts`, the one identity every shell and script signs in
  as; there is no auth bypass). Local-only; it just calls the admin API.

## Local vs prod

Connection config lives in two gitignored profile files:

- `.env.local-stack` — local stack (uses `localhost`, see CSP note below)
- `.env.prod` — hosted/production project

Every command takes `--env=local|prod` (local by default) and injects that
profile's values into its own process; nothing is copied over another file.

## Sign in

Google OAuth is not wired up locally — sign in with the email/password form on
`/login` using the dev credentials above. A real Supabase session cookie
(`sb-localhost-auth-token`) is set; everything downstream (`getCurrentUserId`,
`withUser`, RLS) runs exactly as in production.

## CSP note

`lib/request-guard.ts` `buildCsp` already allows `http://localhost:*` and
`ws://localhost:*` in development (for Vite HMR). The local
profile therefore uses `http://localhost:54321` (not `127.0.0.1`) so the auth
fetch and Realtime WebSocket pass CSP with no code change. The stack binds
`0.0.0.0`, so `localhost` resolves.

## Handy URLs

- Server (dev): http://localhost:3000
- Studio: http://localhost:54323
- Inbucket/Mailpit (local email): http://localhost:54324
- Stop everything: `bunx supabase stop`
