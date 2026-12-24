import { and, eq, inArray, sql } from "drizzle-orm";

import { type db, type Tx } from "@/db";
import { flashcards, items } from "@/db/schema";
import { syncFlashcardsFromNotes } from "@/lib/flashcard-sync.server";
import { ItemConflictError } from "@/lib/safe-action";
import { type Item } from "@/lib/types";
import { normalizeUrl } from "@/lib/url";

export type CreateItemInput = {
  title: string;
  url: string;
  faviconUrl?: string;
  notes?: string;
  id?: string;
  starred?: boolean;
  read?: boolean;
  // Set by createList (lib/lists.server.ts).
  kind?: "item" | "list";
  color?: string;
  position?: number;
};

// Inserts items and, for any created with notes, builds their flashcards from
// the `card` blocks so an item is never born with cards the table lacks.
export const createItems = async (
  tx: Tx | typeof db,
  userId: string,
  inputs: CreateItemInput[],
): Promise<string[]> => {
  if (inputs.length === 0) return [];

  const now = new Date().toISOString();
  const withIds = inputs.map((input) => ({
    input,
    id: input.id ?? crypto.randomUUID(),
  }));
  const ids = withIds.map((entry) => entry.id);

  await tx.insert(items).values(
    withIds.map(({ input, id }) => ({
      id,
      userId,
      title: input.title,
      url: normalizeUrl(input.url) ?? input.url,
      faviconUrl: input.faviconUrl ?? null,
      starred: input.starred ?? false,
      read: input.read ?? false,
      readAt: input.read ? now : null,
      notes: input.notes ?? null,
      kind: input.kind ?? "item",
      color: input.color ?? null,
      position: input.position ?? null,
      createdAt: now,
      updatedAt: now,
    })),
  );

  for (const { input, id } of withIds) {
    if (!input.notes) continue;
    const { normalizedNotes } = await syncFlashcardsFromNotes(
      tx,
      userId,
      id,
      input.notes,
    );
    if (normalizedNotes !== null) {
      await tx
        .update(items)
        .set({ notes: normalizedNotes })
        .where(eq(items.id, id));
    }
  }

  return ids;
};

// The user's items whose (normalized) URL is one of `urls`.
export const findItemsByUrl = async (
  tx: Tx | typeof db,
  userId: string,
  urls: string[],
): Promise<{ url: string; id: string; title: string }[]> => {
  const normalized = urls.map((url) => normalizeUrl(url) ?? url);
  if (normalized.length === 0) return [];
  return tx
    .select({ url: items.url, id: items.id, title: items.title })
    .from(items)
    .where(and(eq(items.userId, userId), inArray(items.url, normalized)));
};

export type UpdateItemFields = {
  title?: string;
  url?: string;
  faviconUrl?: string;
  starred?: boolean;
  notes?: string;
  read?: boolean;
  hiddenFromReview?: boolean;
  // Lists only.
  color?: string;
  position?: number;
};

// A list's colour or place, and nothing else. That is not an edit: it leaves
// updatedAt alone, or moving a list on one device would make a note being
// written on another look out of date.
const onlyArranges = (fields: UpdateItemFields): boolean => {
  const { color, position, ...edits } = fields;
  return (
    (color !== undefined || position !== undefined) &&
    Object.values(edits).every((value) => value === undefined)
  );
};

const updateItem = async (
  tx: Tx | typeof db,
  userId: string,
  itemId: string,
  fields: UpdateItemFields,
): Promise<boolean> => {
  const [owned] = await tx
    .select({ id: items.id, url: items.url })
    .from(items)
    .where(and(eq(items.id, itemId), eq(items.userId, userId)));
  if (!owned) return false;

  const now = new Date().toISOString();
  // Normalize exactly like createItems, so an edited URL can't dodge the
  // duplicate check that compares against stored (normalized) urls. Empty
  // string means "remove the link" and passes through.
  const url =
    fields.url === undefined || fields.url === ""
      ? fields.url
      : (normalizeUrl(fields.url) ?? fields.url);
  // The stored favicon belongs to the old link; without a new one, clients
  // fall back to the new host's.
  const dropsFavicon =
    url !== undefined && url !== owned.url && fields.faviconUrl === undefined;
  const set: Partial<typeof items.$inferInsert> = {
    ...(!onlyArranges(fields) && { updatedAt: now }),
    ...(fields.title !== undefined && { title: fields.title }),
    ...(url !== undefined && { url }),
    ...(fields.faviconUrl !== undefined && { faviconUrl: fields.faviconUrl }),
    ...(dropsFavicon && { faviconUrl: null }),
    ...(fields.starred !== undefined && { starred: fields.starred }),
    ...(fields.notes !== undefined && { notes: fields.notes }),
    ...(fields.read !== undefined && { read: fields.read }),
    ...(fields.hiddenFromReview !== undefined && {
      hiddenFromReview: fields.hiddenFromReview,
    }),
    ...(fields.color !== undefined && { color: fields.color }),
    ...(fields.position !== undefined && { position: fields.position }),
  };

  await tx
    .update(items)
    .set(set)
    .where(and(eq(items.id, itemId), eq(items.userId, userId)));

  return true;
};

/** One item in the list's shape (no preview image, with its card count). */
const getItem = async (
  tx: Tx | typeof db,
  userId: string,
  itemId: string,
): Promise<Item | null> => {
  const row = await tx.query.items.findFirst({
    where: and(eq(items.id, itemId), eq(items.userId, userId)),
  });
  if (!row) return null;
  const [count] = await tx
    .select({ count: sql<number>`count(*)::int` })
    .from(flashcards)
    .where(and(eq(flashcards.itemId, itemId), eq(flashcards.userId, userId)));
  return { ...row, flashcardCount: count?.count ?? 0 };
};

// Optimistic concurrency for notes: a client that read the item at
// `baseUpdatedAt` may only replace its notes if nobody has written it since.
// Compared in Postgres as instants (clients echo the API's own string, whose
// microseconds a JS Date would drop). The row lock holds until the write
// commits, so two racing saves can't both pass.
const assertNotesBase = async (
  tx: Tx | typeof db,
  userId: string,
  itemId: string,
  baseUpdatedAt: string,
) => {
  const [row] = await tx
    .select({
      unchanged: sql<boolean>`${items.updatedAt} = ${baseUpdatedAt}::timestamptz`,
    })
    .from(items)
    .where(and(eq(items.id, itemId), eq(items.userId, userId)))
    .for("update");
  if (!row || row.unchanged) return;
  const current = await getItem(tx, userId, itemId);
  if (current) throw new ItemConflictError(current);
};

// Update an item and, when its notes change, reconcile inline flashcards from
// the new notes (notes is the source of truth). Shared by every notes-write
// path — the web action and the MCP server — so the `flashcards` table never
// drifts from the notes. Gated on ownership (updateItem returns false
// otherwise). When card ids were rewritten (duplicates/missing) or legacy
// `<card>` blocks converted to the fenced format, the normalized
// notes are persisted so the document is stable and won't churn rows next save.
// With `baseUpdatedAt`, a notes change to an item written since then throws
// ItemConflictError instead of overwriting it.
export const updateItemWithCardSync = async (
  tx: Tx | typeof db,
  userId: string,
  itemId: string,
  fields: UpdateItemFields,
  options: { baseUpdatedAt?: string } = {},
): Promise<boolean> => {
  if (options.baseUpdatedAt !== undefined && fields.notes !== undefined) {
    await assertNotesBase(tx, userId, itemId, options.baseUpdatedAt);
  }
  const updated = await updateItem(tx, userId, itemId, fields);
  if (updated && fields.notes !== undefined) {
    const { normalizedNotes } = await syncFlashcardsFromNotes(
      tx,
      userId,
      itemId,
      fields.notes,
    );
    if (normalizedNotes !== null) {
      await updateItem(tx, userId, itemId, { notes: normalizedNotes });
    }
  }
  return updated;
};

export const deleteItems = async (
  tx: Tx | typeof db,
  userId: string,
  itemIds: string[],
): Promise<{ deleted: string[]; notFound: string[] }> => {
  if (itemIds.length === 0) return { deleted: [], notFound: [] };

  const ownedItems = await tx
    .select({ id: items.id })
    .from(items)
    .where(and(inArray(items.id, itemIds), eq(items.userId, userId)));
  const ownedIds = ownedItems.map((i) => i.id);
  const notFound = itemIds.filter((id) => !ownedIds.includes(id));

  if (ownedIds.length === 0) return { deleted: [], notFound };

  await tx
    .delete(flashcards)
    .where(
      and(inArray(flashcards.itemId, ownedIds), eq(flashcards.userId, userId)),
    );
  await tx
    .delete(items)
    .where(and(inArray(items.id, ownedIds), eq(items.userId, userId)));

  return { deleted: ownedIds, notFound };
};
