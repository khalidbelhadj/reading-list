# CLAUDE.md

Guidance for Claude Code in this repository.

## What this is

Reading List: save links, take notes, turn notes into flashcards, review
them. Three folders:

- **`apple/`**: the product, the Mac and iPhone apps (SwiftUI, one package).
  Read `apple/AGENTS.md` (also `apple/CLAUDE.md`) before working there.
- **`server/`**: everything TypeScript. TanStack Start on Vercel over
  Supabase Postgres. It serves the HTTP API the apps sync through
  (`/api/*`), the MCP server (`/api/mcp`), the extension's endpoint, note
  image storage, and four small pages (`/login`, `/oauth/consent`, `/`,
  404). There is no web app.
- **`extension/`**: the Chrome extension, plain JS. Rides the cookie session
  from `/login`; opens items in the app via `readinglist-app://item/<id>`.

## Server layout

| Folder | Holds |
| --- | --- |
| `app/` | TanStack's entry files and `routes/` (thin: each hands off below) |
| `http/` | The HTTP API: `contract.ts` (zod schemas + route table), `dispatch`, `handlers`, one module per resource, the extension, storage and auth callback |
| `mcp/` | The MCP server and its tools |
| `pages/` | The four pages and `ui/` (Button, Input, TextLink, Surface, Spinner) |
| `lib/` | Domain logic: items, card format and sync, scheduler, search, urls, settings, auth |
| `db/` | Schema, `setup.sql`, `migrations/` |
| `scripts/` | Generators, backend profiles, backups |
| `docs/` | The card format, the agents guide (both served over MCP), `notes/` |

## Commands

Run in `server/`, always with `bun` (never npm/npx).

- `bun run dev [--env=local|prod]`: the server on :3000. `local` (the
  Supabase stack in Docker) is the default; production is always explicit.
  If asked to run it, run it in the background and read its output.
- `bun run check`: **run before declaring a change done.** `check:server`
  (OpenAPI and fixture drift, `tsc`, `eslint --max-warnings 0`, `bun test`,
  `knip`) then `check:apple` (`../apple/scripts/lint.sh`, `swift test`).
  Zero errors and zero warnings.
- `bun run gen:openapi`: regenerate `http/openapi.json` from
  `http/contract.ts`. The Swift client is generated from it at build time.
- `bun run gen:fixtures`: regenerate the fixtures `swift test` replays
  through the Swift ports of the scheduler, review order and card format.
- `bun run db:setup [--env=…]`: apply `db/setup.sql` (RLS, policies, grants,
  trigram indexes, the Realtime sync trigger, the storage bucket).
- `bun run db:sql <file> [--env=…]`: apply a migration from `db/migrations/`.
- `bun run dev:token`: a bearer token for the local dev user, for curl.
- `bun run build`: production build. Avoid unless asked.

## Database

Four tables in `db/schema.ts`: `items` (a list is an item with
`kind = 'list'`), `list_items` (who is in which list, `docs/lists.md`),
`flashcards` (SRS state inline), `user_settings` (one jsonb blob per user, `lib/settings.ts`). Schema
changes are explicit SQL in `db/migrations/`, applied with `db:sql`, then
`db:setup`. `db:push` (drizzle-kit) drops RLS, policies and indexes it
doesn't manage; if you ever use it, run `db:setup` right after.

Never write to production from a script or a check without being asked;
`--env=prod` is the only way to reach it. Snapshot before and after a
migration to prove it landed.

## Server conventions

- **New API route**: add it to `http/contract.ts`, implement it in `http/`,
  map it in `http/handlers.server.ts`, run `gen:openapi`, use it from Swift.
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
- **`cookie-es` stays a direct dependency**: nitro bundles TanStack's
  server entry against the root copy; without it the build fails.
- Server-only modules end in `.server.ts`; page code (`pages/`,
  `app/routes/*.tsx`) may not import the db, `http/`, `mcp/` or `*.server`
  modules (lint-enforced).
- Size budgets (lint-enforced): 500 lines per file, 250 per function,
  complexity 25. Split, don't raise the limit.
- Imports are auto-sorted: `bun x eslint . --fix`.
- No `eslint-disable`. Full variable names. `const X = () =>` for
  components and hooks. UI copy: sentence case, no `·` separators, no em
  dashes.

## Notes

`server/docs/notes/` and `apple/docs/decisions.md` are this repo's memory of
*why*: past bugs, root causes, decisions. Search them before re-deriving
anything. After fixing a non-obvious bug (the symptom far from the cause,
the obvious fix wrong), add a note: symptom, cause, fix, what generalises.
