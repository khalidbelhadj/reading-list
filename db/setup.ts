// Applies a SQL file to the backend's database. With no file, db/setup.sql:
// the post-schema DDL (extensions, search indexes, row-level security,
// policies, grants, Realtime sync trigger) that `drizzle-kit push` does not
// manage. A migration in db/migrations/ is applied the same way.
//
//   bun run db:setup [--env=local|prod]
//   bun run db:sql db/migrations/<file>.sql [--env=local|prod]
import postgres from "postgres";

import { applyBackend } from "../scripts/profiles";

applyBackend();

const target =
  process.argv.slice(2).find((arg) => arg.endsWith(".sql")) ?? "db/setup.sql";

const url = process.env.DATABASE_URL;
if (!url) {
  console.error("DATABASE_URL is required (set it in the backend profile).");
  process.exit(1);
}

// max: 1 — setup.sql contains its own BEGIN/COMMIT, which postgres.js only
// allows on a single-connection client (UNSAFE_TRANSACTION otherwise). onnotice
// swallows the harmless "already exists, skipping" notices from the idempotent
// guards.
const sql = postgres(url, { prepare: false, max: 1, onnotice: () => {} });

try {
  await sql.file(target);
  console.log(`✓ ${target} applied`);
} catch (error) {
  console.error(`✗ Failed to apply ${target}:`, error);
  process.exitCode = 1;
} finally {
  await sql.end();
}
