// Server-only implementations behind the HTTP API (http/handlers.server.ts)
// and the extension endpoint.
import { and, eq } from "drizzle-orm";

import { items } from "@/db/schema";
import { withCurrentUser } from "@/lib/db-helpers.server";
import {
  createItems as createItemsLib,
  deleteItems as deleteItemsLib,
  updateItemWithCardSync,
} from "@/lib/items.server";
import {
  createList as createListLib,
  type CreateListInput,
} from "@/lib/lists.server";
import { ActionError, safeAction } from "@/lib/safe-action";
import {
  createItemSchema,
  deleteItemSchema,
  parseInput,
  updateItemSchema,
} from "@/lib/schemas";
import { type DuplicateItem, normalizeUrl } from "@/lib/url";

export const deleteItem = safeAction(async function deleteItem(itemId: string) {
  parseInput(deleteItemSchema, { itemId });
  await withCurrentUser((tx, userId) => deleteItemsLib(tx, userId, [itemId]));
}, "Could not delete item. Please try again.");

export type CreateItemResult =
  { ok: true; itemId: string } | { ok: false; duplicate: DuplicateItem };

export const createItem = safeAction(async function createItem(
  title: string,
  url: string,
  faviconUrl?: string,
  notes?: string,
  id?: string,
  allowDuplicateUrl?: boolean,
): Promise<CreateItemResult> {
  parseInput(createItemSchema, { title, url, faviconUrl, notes, id });
  return withCurrentUser(async (tx, userId) => {
    if (!allowDuplicateUrl) {
      const normalized = normalizeUrl(url);
      if (normalized) {
        const [existing] = await tx
          .select({
            id: items.id,
            title: items.title,
            url: items.url,
            faviconUrl: items.faviconUrl,
          })
          .from(items)
          .where(and(eq(items.userId, userId), eq(items.url, normalized)))
          .limit(1);
        if (existing) return { ok: false as const, duplicate: existing };
      }
    }
    const [itemId] = await createItemsLib(tx, userId, [
      { title, url, faviconUrl, notes, id },
    ]);
    if (itemId === undefined) {
      throw new ActionError("Failed to create item.");
    }
    return { ok: true as const, itemId };
  });
}, "Could not create item. Please try again.");

export const createList = safeAction(async function createList(
  input: CreateListInput,
): Promise<CreateItemResult> {
  const itemId = await withCurrentUser((tx, userId) =>
    createListLib(tx, userId, input),
  );
  return { ok: true, itemId };
}, "Could not create list. Please try again.");

export const updateItem = safeAction(async function updateItem(
  itemId: string,
  fields: {
    title?: string;
    url?: string;
    faviconUrl?: string;
    starred?: boolean;
    notes?: string;
    read?: boolean;
    hiddenFromReview?: boolean;
    color?: string;
    position?: number;
  },
  baseUpdatedAt?: string,
): Promise<{ updatedAt: string | null }> {
  parseInput(updateItemSchema, { itemId, fields });
  // The item's updatedAt after the write, in the same form the list returns,
  // so a client can use it as the base of its next notes save.
  return withCurrentUser(async (tx, userId) => {
    await updateItemWithCardSync(tx, userId, itemId, fields, {
      baseUpdatedAt,
    });
    const [row] = await tx
      .select({ updatedAt: items.updatedAt })
      .from(items)
      .where(and(eq(items.id, itemId), eq(items.userId, userId)));
    return { updatedAt: row?.updatedAt ?? null };
  });
}, "Could not update item. Please try again.");
