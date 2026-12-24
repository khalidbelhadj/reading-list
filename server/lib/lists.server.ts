// Lists in the database: creating one, ordering them, and which items are in
// them. A list is a row of `items` (docs/lists.md), so its title, notes and
// deletion go through lib/items.server.ts like any item's.
import { and, asc, desc, eq, inArray, sql } from "drizzle-orm";

import { type db, type Tx } from "@/db";
import { items, listItems } from "@/db/schema";
import { createItems, updateItemWithCardSync } from "@/lib/items.server";
import { leastUsedColor, positionAt } from "@/lib/lists";
import { ActionError, NotFoundError } from "@/lib/safe-action";

type Connection = Tx | typeof db;

const isList = (userId: string) =>
  and(eq(items.userId, userId), eq(items.kind, "list"));

/** Every list in order, with how many items it has. */
export const getLists = (tx: Connection, userId: string) =>
  tx
    .select({
      id: items.id,
      title: items.title,
      color: items.color,
      starred: items.starred,
      position: items.position,
      updatedAt: items.updatedAt,
      itemCount: sql<number>`count(${listItems.itemId})::int`,
    })
    .from(items)
    .leftJoin(listItems, eq(listItems.listId, items.id))
    .where(isList(userId))
    .groupBy(items.id)
    .orderBy(asc(items.position), asc(items.createdAt), asc(items.id));

export type CreateListInput = {
  id?: string;
  title: string;
  notes?: string;
  color?: string;
  position?: number;
};

/** Adds a list: at the end, in the colour used least, unless told otherwise. */
export const createList = async (
  tx: Connection,
  userId: string,
  input: CreateListInput,
): Promise<string> => {
  const lists = await getLists(tx, userId);
  // A create sent again because its answer was lost.
  if (input.id && lists.some((list) => list.id === input.id)) return input.id;
  const [id] = await createItems(tx, userId, [
    {
      ...input,
      url: "",
      kind: "list",
      color: input.color ?? leastUsedColor(lists.map((list) => list.color)),
      position:
        input.position ??
        positionAt(
          lists.map((list) => list.position ?? 0),
          lists.length,
        ),
    },
  ]);
  if (id === undefined) throw new ActionError("Failed to create list.");
  return id;
};

/** Changes a list's name, colour, star or place (0 is first). */
export const updateList = async (
  tx: Connection,
  userId: string,
  listId: string,
  change: { title?: string; color?: string; starred?: boolean; index?: number },
): Promise<void> => {
  const lists = await getLists(tx, userId);
  if (!lists.some((list) => list.id === listId)) {
    throw new NotFoundError(`List ${listId} not found.`);
  }
  const { index, ...fields } = change;
  const others = lists
    .filter((list) => list.id !== listId)
    .map((list) => list.position ?? 0);
  await updateItemWithCardSync(tx, userId, listId, {
    ...fields,
    ...(index !== undefined && { position: positionAt(others, index) }),
  });
};

/** Every membership, for the apps' pull. */
export const getListItems = (tx: Connection, userId: string) =>
  tx
    .select({ listId: listItems.listId, itemId: listItems.itemId })
    .from(listItems)
    .where(eq(listItems.userId, userId))
    .orderBy(asc(listItems.listId), asc(listItems.itemId));

/** The lists an item is in, in order. */
export const getListsOfItem = (
  tx: Connection,
  userId: string,
  itemId: string,
) =>
  tx
    .select({ id: items.id, title: items.title })
    .from(listItems)
    .innerJoin(items, eq(items.id, listItems.listId))
    .where(and(eq(listItems.userId, userId), eq(listItems.itemId, itemId)))
    .orderBy(asc(items.position));

/** The items in a list, newest first. */
export const getItemsInList = (
  tx: Connection,
  userId: string,
  listId: string,
) =>
  tx
    .select({ id: items.id, title: items.title })
    .from(listItems)
    .innerJoin(items, eq(items.id, listItems.itemId))
    .where(and(eq(listItems.userId, userId), eq(listItems.listId, listId)))
    .orderBy(desc(items.createdAt), asc(items.id));

const assertList = async (tx: Connection, userId: string, listId: string) => {
  const [list] = await tx
    .select({ id: items.id })
    .from(items)
    .where(and(isList(userId), eq(items.id, listId)));
  if (!list) throw new NotFoundError(`List ${listId} not found.`);
};

/**
 * Puts items in a list, all or nothing. Being there already is fine. The
 * foreign keys see every user's rows, so ownership is checked here, and that
 * one side is a list and the other is not.
 */
export const addToList = async (
  tx: Connection,
  userId: string,
  listId: string,
  itemIds: string[],
): Promise<void> => {
  await assertList(tx, userId, listId);
  const owned = await tx
    .select({ id: items.id })
    .from(items)
    .where(
      and(
        inArray(items.id, itemIds),
        eq(items.userId, userId),
        eq(items.kind, "item"),
      ),
    );
  const found = new Set(owned.map((item) => item.id));
  const missing = itemIds.filter((id) => !found.has(id));
  if (missing.length > 0) {
    throw new NotFoundError(
      `Not items: ${missing.join(", ")}. Nothing was added.`,
    );
  }
  await tx
    .insert(listItems)
    .values([...found].map((itemId) => ({ userId, listId, itemId })))
    .onConflictDoNothing();
};

/** Takes items out of a list. Not being there is fine. */
export const removeFromList = async (
  tx: Connection,
  userId: string,
  listId: string,
  itemIds: string[],
): Promise<void> => {
  await tx
    .delete(listItems)
    .where(
      and(
        eq(listItems.userId, userId),
        eq(listItems.listId, listId),
        inArray(listItems.itemId, itemIds),
      ),
    );
};
