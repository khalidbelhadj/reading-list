# Developing

One server, two apps, one extension. This is how to run them against a
backend.

## Backends

Two profile files, one flag. `local` is the default for every command;
production is always an explicit `--env=prod`.

| Backend | File | What it is |
| --- | --- | --- |
| `local` | `.env.local-stack` | the local Supabase stack (`bunx supabase start`) |
| `prod` | `.env.prod` | the hosted project: real data |

`scripts/profiles.ts` is the one place that knows the files.

## Signing in

There is no auth bypass. The local stack has one standard user,
`dev@reading.local` / `devpassword123` (`DEV_USER` in `scripts/profiles.ts`,
created by `bun run db:setup-local`).

| Client | How |
| --- | --- |
| Apps | "Developer sign-in" on the welcome screen (local), Google (production) |
| Browser (extension, MCP consent) | `/login`: Google, plus email and password on the local stack |
| Scripts, curl, agents | `bun run --silent dev:token` prints a bearer token |

The apps sign in to Google through the system browser and come back on
their own scheme (`readinglist-app://auth/callback`, or
`readinglist-app-dev://` for debug builds), so both must be in the Supabase
project's redirect allow list.

## Run

```bash
bunx supabase start                 # the local backend
bun run dev                         # the server on :3000
apple/scripts/build.sh              # both apps
open "apple/build/DerivedData/Build/Products/Debug/Reading List.app"
apple/scripts/shot.sh ios home      # the iPhone app in the simulator
```

A debug build talks to `http://localhost:3000`. On a real iPhone,
`apple/scripts/device.sh` builds and installs it pointed at this Mac (start
the server with `__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS=.local bun run dev
--host`), or `apple/scripts/device.sh prod` for a Release build against
production. A free Apple ID's signature lasts 7 days: run it again weekly.
`apple/scripts/release-mac.sh` builds the Mac app for production.

## Database

```bash
bun run db:setup [--env=prod]                        # db/setup.sql
bun run db:sql db/migrations/<file>.sql [--env=prod] # a migration, then db:setup
bun run db:seed                                      # sample data (local)
scripts/backup-prod.sh                               # dump production (read-only)
bun scripts/copy-prod-user.ts                        # copy your data into the local stack
```

## Check

`bun run check` is the whole thing: `check:server` (OpenAPI and fixture
drift, `tsc`, `eslint`, `bun test`, `knip`) then `check:apple`
(`apple/scripts/lint.sh`, `swift test`). CI runs the halves as separate jobs
(`.github/workflows/check.yml`).

## Shared between the server and the apps

Never re-derived by hand:

- **Generated**: the HTTP contract (`lib/api/contract.ts` →
  `openapi/openapi.json` → the Swift client, at build time).
- **Ported with a fixture test**: the scheduler, the review order and the
  card format. `bun run gen:fixtures` runs the TypeScript originals;
  `swift test` replays the fixtures through the ports.

## Deploy

The server deploys to Vercel from `main` (`bun run build`, nitro emits the
Vercel layout). Schema changes go out as a migration: deploy the server that
no longer needs the old shape first, then run the migration against
production.
