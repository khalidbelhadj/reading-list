// Server side of lib/notes-ops.ts: the locked read-transform-write every
// agent notes change goes through, and the reverse links of an item.
import { and, eq, ilike, ne } from "drizzle-orm";

import { type db, type Tx } from "@/db";
import { items } from "@/db/schema";
import { updateItemWithCardSync } from "@/lib/items.server";
import { itemLink, linksTo, type NotesResult } from "@/lib/notes-ops";
import { ActionError } from "@/lib/safe-action";

/**
 * Read an item's notes under a row lock, transform them, and save the result
 * through the one notes write path (updateItemWithCardSync, which also
 * reconciles flashcards). The lock holds to commit, so an app saving the same
 * item waits rather than interleaving. A failed transform saves nothing and
 * its message reaches the caller. Returns the item's updatedAt after.
 */
export const rewriteNotes = async (
  tx: Tx | typeof db,
  userId: string,
  itemId: string,
  transform: (notes: string) => NotesResult,
): Promise<{ updatedAt: string }> => {
  const owned = and(eq(items.id, itemId), eq(items.userId, userId));
  const [row] = await tx
    .select({ notes: items.notes, updatedAt: items.updatedAt })
    .from(items)
    .where(owned)
    .for("update");
  if (!row) throw new ActionError(`Item ${itemId} not found.`);

  const result = transform(row.notes ?? "");
  if (!result.ok) throw new ActionError(result.error);
  if (result.notes === (row.notes ?? "")) return { updatedAt: row.updatedAt };

  await updateItemWithCardSync(tx, userId, itemId, { notes: result.notes });
  const [after] = await tx
    .select({ updatedAt: items.updatedAt })
    .from(items)
    .where(owned);
  return { updatedAt: after?.updatedAt ?? row.updatedAt };
};

/** Items whose notes link to this one (`readinglist://item/<id>`). */
export const getLinkedFrom = async (
  tx: Tx | typeof db,
  userId: string,
  itemId: string,
): Promise<{ id: string; title: string }[]> => {
  const pattern = `%${itemLink(itemId).replace(/[\\%_]/g, "\\$&")}%`;
  const rows = await tx
    .select({ id: items.id, title: items.title, notes: items.notes })
    .from(items)
    .where(
      and(
        eq(items.userId, userId),
        ne(items.id, itemId),
        ilike(items.notes, pattern),
      ),
    );
  return rows
    .filter((row) => linksTo(row.notes ?? "", itemId))
    .map(({ id, title }) => ({ id, title }));
};
