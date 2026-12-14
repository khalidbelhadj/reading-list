/**
 * Rewrite every item's legacy `<card>` blocks in the fenced card format
 * (docs/card-format.md), ids kept, so no card loses its review schedule.
 *
 *   bun scripts/migrate-card-format.ts [--env=local|prod] [--dry-run]
 *
 * Local by default; production only with an explicit `--env=prod`. Each item
 * that needs it is saved through the app's own notes write path
 * (updateItemWithCardSync, as the user, under RLS), exactly as if the notes
 * had been saved from an editor, so the `flashcards` table is reconciled in
 * the same transaction. Ids are kept, so normally no row changes; anything
 * the sync would do anyway (a card with no id or a duplicate id gets a fresh
 * one; a row that had drifted from its notes is corrected) is counted and
 * printed. Idempotent: notes already in the new format are not touched.
 */
import { describeBackend, resolveBackend, takeEnvFlag } from "./profiles";

const { env, rest } = takeEnvFlag(process.argv.slice(2));
const dryRun = rest.includes("--dry-run");
const unknown = rest.filter((arg) => arg !== "--dry-run");
if (unknown.length > 0) {
  console.error(
    "usage: bun scripts/migrate-card-format.ts [--env=local|prod] [--dry-run]",
  );
  process.exit(2);
}

const backend = resolveBackend(env);
const databaseUrl = backend.values.DATABASE_URL;
if (!databaseUrl) {
  console.error(`${backend.file} has no DATABASE_URL.`);
  process.exit(1);
}
// `@/db` opens its client from DATABASE_URL when it is first imported.
process.env.DATABASE_URL = databaseUrl;
console.log(describeBackend(backend));
console.log(dryRun ? "dry run: nothing is written" : "writing changes");

const { and, eq, isNotNull } = await import("drizzle-orm");
const { db, withUser } = await import("@/db");
const { flashcards, items } = await import("@/db/schema");
const { normalizeCardIds, parseCardsFromNotes, scanCards } =
  await import("@/lib/card-parse");
const { diffCards } = await import("@/lib/flashcard-sync.server");
const { updateItemWithCardSync } = await import("@/lib/items.server");

type Card = { id: string | null; front: string; back: string };

// A converted note must read back to the same cards: same ids, same sides.
// Only cards that had no usable id, or a duplicate one, may differ (they get
// fresh ids, as on any save).
const keepsCards = (before: Card[], after: Card[]): boolean => {
  const afterById = new Map(after.map((card) => [card.id, card]));
  const seen = new Set<string>();
  return before.every((card) => {
    if (card.id === null || seen.has(card.id)) return true;
    seen.add(card.id);
    const converted = afterById.get(card.id);
    return (
      converted !== undefined &&
      converted.front === card.front &&
      converted.back === card.back
    );
  });
};

const counts = {
  items: 0,
  itemsWithCards: 0,
  cards: 0,
  legacyCards: 0,
  itemsConverted: 0,
  freshIds: 0,
  rowInserts: 0,
  rowUpdates: 0,
  rowDeletes: 0,
  skipped: 0,
};

const rows = await db
  .select({ id: items.id, userId: items.userId, notes: items.notes })
  .from(items)
  .where(isNotNull(items.notes));

for (const row of rows) {
  const notes = row.notes ?? "";
  counts.items++;
  const blocks = scanCards(notes);
  if (blocks.length === 0) continue;
  counts.itemsWithCards++;
  counts.cards += blocks.length;
  counts.legacyCards += blocks.filter(
    (block) => block.format === "legacy",
  ).length;

  const { notes: converted, changed } = normalizeCardIds(notes);
  if (!changed) continue;

  const before = parseCardsFromNotes(notes);
  const after = parseCardsFromNotes(converted);
  if (!keepsCards(before, after)) {
    counts.skipped++;
    console.error(`skipped ${row.id}: its cards would not read back the same`);
    continue;
  }
  const keptIds = new Set(before.map((card) => card.id));
  counts.freshIds += after.filter((card) => !keptIds.has(card.id)).length;

  const existing = await db
    .select({
      id: flashcards.id,
      front: flashcards.front,
      back: flashcards.back,
    })
    .from(flashcards)
    .where(
      and(eq(flashcards.itemId, row.id), eq(flashcards.userId, row.userId)),
    );
  const diff = diffCards(after, existing);
  counts.rowInserts += diff.toInsert.length;
  counts.rowUpdates += diff.toUpdate.length;
  counts.rowDeletes += diff.toDelete.length;
  if (diff.toInsert.length + diff.toUpdate.length + diff.toDelete.length > 0) {
    console.log(
      `${row.id}: sync will insert ${diff.toInsert.length}, update ${diff.toUpdate.length}, delete ${diff.toDelete.length} row(s)`,
    );
  }

  counts.itemsConverted++;
  if (dryRun) continue;
  await withUser(row.userId, (tx) =>
    updateItemWithCardSync(tx, row.userId, row.id, { notes: converted }),
  );
}

console.log(counts);
process.exit(0);
