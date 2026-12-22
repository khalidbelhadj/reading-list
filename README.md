# Reading List

Save links, take notes on them, turn the notes into flashcards and review
them on a schedule. Native apps for Mac and iPhone, a Chrome extension for
saving from the browser, and an MCP server so Claude can read and write the
same library.

![The Mac app: a long reading list in the sidebar, an item open with its video preview, notes and two flashcards](.github/screenshot.webp)

| Folder | What |
| --- | --- |
| [`apple/`](apple) | The Mac and iPhone apps: one Swift package, widgets and App Intents. |
| [`server/`](server) | The server the apps sync through (TanStack Start on Vercel, Supabase Postgres): the HTTP API, the MCP server, the extension endpoint, and the sign-in and consent pages. |
| [`extension/`](extension) | The Chrome extension: save the current page. |

Each folder has its own docs: `apple/docs/`, `server/docs/` (the card
format, what agents can do, and `notes/` on past bugs and decisions) and
`extension/README.md`.

## Run

You need Bun, Docker, Xcode 26 and XcodeGen.

```bash
cd server
bunx supabase start          # the local backend
bun install
bun run db:setup-local       # once: the dev user
bun run dev                  # the server on :3000
cd ../apple
scripts/build.sh             # both apps
open "build/DerivedData/Build/Products/Debug/Reading List.app"
```

Every server command takes `--env=local|prod`. `local` (the stack in
Docker, `server/.env.local-stack`) is the default; production
(`server/.env.prod`) is always explicit.

## Signing in

| Client | How |
| --- | --- |
| Apps | "Developer sign-in" on the welcome screen (local), Google (production) |
| Extension and Claude | `/login` on the server: Google, plus email and password on the local stack |
| Scripts and curl | `bun run --silent dev:token` prints a bearer token |

The local user is `dev@reading.local` / `devpassword123`. The apps come back
from Google on `readinglist-app://auth/callback` (`readinglist-app-dev://`
for debug builds); both must be in Supabase's redirect allow list.

## iPhone

`apple/scripts/device.sh prod` builds, signs and installs a production build
on a connected iPhone. A free Apple ID's signature lasts 7 days: run it
again weekly. `apple/scripts/release-mac.sh` builds the Mac app.

## Database

In `server/`:

```bash
bun run db:setup [--env=prod]                        # db/setup.sql: RLS, policies, sync trigger
bun run db:sql db/migrations/<file>.sql [--env=prod] # a migration, then db:setup
scripts/backup-prod.sh                               # dump production (read-only)
bun scripts/copy-prod-user.ts                        # copy your data into the local stack
```

## Check

`bun run check` in `server/` runs everything: the server (OpenAPI and
fixture drift, `tsc`, `eslint`, `bun test`, `knip`), then the apps
(`apple/scripts/lint.sh`, `swift test`). CI runs the two as separate jobs.

What the server and apps share is never written twice by hand: the Swift
client is generated from `server/http/openapi.json`, and the scheduler,
review order and card format have fixture tests that replay the TypeScript
results through the Swift ports.

## Deploy

The server deploys to Vercel from `main` (project root directory
`server`). Schema changes go out as a migration: deploy the server that no
longer needs the old shape first, then run the migration against production.
