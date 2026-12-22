# Sign-in failed with "Database error querying schema": leaked dev DB pools

**Symptom.** Password sign-in against the local stack (the native apps'
developer sign-in, `scripts/dev-token.ts`) returned 500 "Database error
querying schema". Nothing was wrong with the user or the auth schema.

**Cause.** Postgres was out of connection slots (auth's log: "remaining
connection slots are reserved for roles with the SUPERUSER attribute").
`pg_stat_activity` showed 72 idle `postgres.js` connections from one
`vite dev` process. `db/index.ts` created its pool at module scope with no
`idle_timeout`; the Vite dev server re-evaluates server modules on reloads
and per server environment, so every evaluation opened a new pool of up to
10 connections and abandoned the previous one with its connections held
open forever. Bursts of API traffic (two native apps syncing while
screenshots relaunched them) filled each new pool.

**Fix.** The pool lives on `globalThis` (one per process) and has
`idle_timeout: 20`, so even an orphaned pool drains itself.

**Generalises.** A Postgres error from auth or PostgREST on the local stack
is worth a `select usename, application_name, count(*) from
pg_stat_activity group by 1, 2` before anything else. Any module-scope
resource in server code (pools, sockets, watchers) needs a global cache in
dev.
