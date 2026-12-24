// Server-only implementations behind the HTTP API's list routes. A list
// itself is an item (http/items.ts); these are the items in it.
import { withCurrentUser } from "@/lib/db-helpers.server";
import {
  addToList as addToListLib,
  getListItems,
  removeFromList as removeFromListLib,
} from "@/lib/lists.server";
import { safeAction } from "@/lib/safe-action";
import { listMembershipSchema, parseInput } from "@/lib/schemas";

export const fetchListItems = safeAction(async function fetchListItems() {
  return withCurrentUser((tx, userId) => getListItems(tx, userId));
}, "Could not load lists. Please try again.");

export const addToList = safeAction(async function addToList(
  listId: string,
  itemId: string,
) {
  parseInput(listMembershipSchema, { listId, itemId });
  await withCurrentUser((tx, userId) =>
    addToListLib(tx, userId, listId, [itemId]),
  );
}, "Could not add to the list. Please try again.");

export const removeFromList = safeAction(async function removeFromList(
  listId: string,
  itemId: string,
) {
  parseInput(listMembershipSchema, { listId, itemId });
  await withCurrentUser((tx, userId) =>
    removeFromListLib(tx, userId, listId, [itemId]),
  );
}, "Could not remove from the list. Please try again.");
