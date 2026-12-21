# CLAUDE.md

Guidance for Claude Code in this repository.

## What this is

Reading List: save links, take notes, turn notes into flashcards, review
them. The product is the **Mac and iPhone apps in `apple/`** (SwiftUI, one
package). The rest of the repo is what they need:

- **The server** (`app/`, `lib/`, `db/`): TanStack Start on Vercel over
  Supabase Postgres. It serves the HTTP API the apps sync through
  (`/api/*`), the MCP server (`/api/mcp`), the Chrome extension's endpoint
  (`/api/extension/items`), note-image storage (`/api/storage/*`), and four
  small pages: `/login`, `/oauth/consent` (MCP clients), `/` (signed in)
  and the 404. There is no web app.
- **The extension** (`extension/`): plain JS, rides the cookie session from
  `/login`, opens items in the app via `readinglist-app://item/<id>`.

Working in `apple/`? Read `apple/AGENTS.md` (also `apple/CLAUDE.md`) first;
it has its own rules, scripts and docs.

## Commands

All commands use `bun` (never npm/npx).

- `bun run dev [--env=local|prod]`: the server on :3000. `local` (the
  Supabase stack in Docker) is the default; production is always explicit.
  If asked to run it, run it in the background and read its output.
- `bun run check`: **run before declaring a change done.** `check:server`
  (OpenAPI and fixture drift, `tsc`, `eslint --max-warnings 0`, `bun test`,
  `knip`) then `check:apple` (`apple/scripts/lint.sh`, `swift test`).
  Zero errors and zero warnings.
- `bun run gen:openapi`: regenerate `openapi/openapi.json` from
  `lib/api/contract.ts`. The Swift client is generated from it at build time.
- `bun run gen:fixtures`: regenerate the fixtures `swift test` replays
  through the Swift ports of the scheduler, review order and card format.
- `bun run db:setup [--env=…]`: apply `db/setup.sql` (RLS, policies, grants,
  trigram indexes, the Realtime sync trigger, the storage bucket).
- `bun run db:sql <file> [--env=…]`: apply a migration from `db/migrations/`.
- `bun run dev:token`: a bearer token for the local dev user, for curl.
- `bun run build`: production build. Avoid unless asked.

## Database

Three tables in `db/schema.ts`: `items`, `flashcards` (SRS state inline),
`user_settings` (one jsonb blob per user, `lib/settings.ts`). Schema
changes are explicit SQL in `db/migrations/`, applied with `db:sql`, then
`db:setup`. `db:push` (drizzle-kit) drops RLS, policies and indexes it
doesn't manage; if you ever use it, run `db:setup` right after.

Never write to production from a script or a check without being asked;
`--env=prod` is the only way to reach it.

## Server conventions

- **The API contract is `lib/api/contract.ts`**: zod schemas and a route
  table. Handlers are `app/api/handlers.server.ts`, dispatched by
  `app/routes/api.$.ts`. Add a route there, implement it in
  `app/actions/*`, run `gen:openapi`, and use it from Swift.
- **Every notes write goes through `updateItemWithCardSync`**
  (`lib/items.server.ts`): card blocks in the notes are the source of truth
  and the `flashcards` table is reconciled from them
  (`lib/flashcard-sync.server.ts`, parser `lib/card-parse.ts`, format
  `docs/card-format.md`).
- **Cross-device sync**: a DB trigger broadcasts `data-changed` on the
  per-user Realtime topic `items-sync:<userId>`; the apps pull on it.
- **Logic that exists in TypeScript and Swift must agree** (scheduler
  `lib/srs.ts`, review order `lib/review-order.ts`, card format): change
  both and regenerate the fixtures.
- **Settings are loose**: the server names the keys the apps use and keeps
  unknown ones in the blob.
- **MCP parity** (`docs/agents.md`): when the apps gain an action, the MCP
  server gains a tool.
- Server-only modules end in `.server.ts`; page code (`app/routes/*.tsx`,
  `components/`) may not import the db or `*.server` modules
  (lint-enforced).
- Size budgets (lint-enforced): 500 lines per file, 250 per function,
  complexity 25. Split, don't raise the limit.
- Imports are auto-sorted: `bun x eslint . --fix`.
- No `eslint-disable`. Full variable names. `const X = () =>` for
  components and hooks.

## Pages

The four pages share `components/notice.tsx` (the card with the app mark)
and the few kit components left in `components/system/` (Button, Input,
Spinner, TextLink, Surface). They follow the system appearance. UI copy:
sentence case, no `·` separators, no em dashes.

## Notes

`notes/` is this repo's memory of *why*: past bugs, root causes, decisions.
Search it before re-deriving anything. After fixing a non-obvious bug (the
symptom far from the cause, the obvious fix wrong), add a note: symptom,
cause, fix, what generalises. `apple/docs/decisions.md` is the same for the
apps.
