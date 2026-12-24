// MCP tools for lists: named, coloured groups of items (docs/lists.md). A
// list is an item, so its notes and flashcards go through the item and card
// tools with the list's id.
import { withUser } from "@/db";
import { deleteItems } from "@/lib/items.server";
import { LIST_COLORS } from "@/lib/lists";
import {
  addToList,
  createList,
  getLists,
  removeFromList,
  updateList,
} from "@/lib/lists.server";
import { NotFoundError } from "@/lib/safe-action";

import {
  createListSchema,
  deleteListSchema,
  getListsSchema,
  listMembersSchema,
  updateListSchema,
} from "./schemas";
import { defineTool, type JsonSchema, jsonText, type McpTool } from "./tool";
import { type GetListsResponse, type ListWriteResponse } from "./types";

const color = { type: "string", enum: LIST_COLORS };

const membersInput: JsonSchema = {
  type: "object",
  properties: {
    list_id: { type: "string" },
    item_ids: { type: "array", items: { type: "string" } },
  },
  required: ["list_id", "item_ids"],
};

export const LIST_TOOLS: Record<string, McpTool> = {
  get_lists: defineTool({
    description:
      "The person's lists, in their order, with colour and item count. An item can be in several lists. A list has notes and flashcards of its own: use its id with get_item, edit_item_notes, append_to_notes and add_flashcards. For the items in one, use get_items with list_id.",
    inputSchema: { type: "object", properties: {} },
    schema: getListsSchema,
    handle: async (_parsed, userId) => {
      const lists = await withUser(userId, (tx) => getLists(tx, userId));
      return jsonText<GetListsResponse>(
        lists.map(({ id, title, color, starred, itemCount, updatedAt }) => ({
          id,
          title,
          color,
          starred,
          itemCount,
          updatedAt,
        })),
      );
    },
  }),

  create_list: defineTool({
    description:
      "Make a list, last in the order, optionally with items in it. Without a colour it gets the one used least. Returns its id.",
    inputSchema: {
      type: "object",
      properties: {
        title: { type: "string" },
        color,
        notes: { type: "string", description: "Markdown." },
        item_ids: { type: "array", items: { type: "string" } },
      },
      required: ["title"],
    },
    schema: createListSchema,
    handle: async ({ item_ids: itemIds = [], ...list }, userId) => {
      const id = await withUser(userId, async (tx) => {
        const listId = await createList(tx, userId, list);
        if (itemIds.length > 0) await addToList(tx, userId, listId, itemIds);
        return listId;
      });
      return jsonText<ListWriteResponse>({ id });
    },
  }),

  update_list: defineTool({
    description:
      "Change a list's title, colour, star or place in the order (1 is first).",
    inputSchema: {
      type: "object",
      properties: {
        id: { type: "string" },
        title: { type: "string" },
        color,
        starred: { type: "boolean" },
        place: { type: "number", description: "1 is first." },
      },
      required: ["id"],
    },
    schema: updateListSchema,
    handle: async ({ id, place, ...fields }, userId) => {
      await withUser(userId, (tx) =>
        updateList(tx, userId, id, {
          ...fields,
          ...(place !== undefined && { index: place - 1 }),
        }),
      );
      return jsonText<ListWriteResponse>({ id });
    },
  }),

  delete_list: defineTool({
    description:
      "Delete a list with its own notes and flashcards. The items in it stay. This can't be undone.",
    inputSchema: {
      type: "object",
      properties: { id: { type: "string" } },
      required: ["id"],
    },
    schema: deleteListSchema,
    handle: async ({ id }, userId) => {
      await withUser(userId, async (tx) => {
        const lists = await getLists(tx, userId);
        if (!lists.some((list) => list.id === id)) {
          throw new NotFoundError(`List ${id} not found.`);
        }
        await deleteItems(tx, userId, [id]);
      });
      return jsonText<ListWriteResponse>({ id });
    },
  }),

  add_to_list: defineTool({
    description:
      "Put items in a list, all or nothing. They stay in any other lists; being there already is fine.",
    inputSchema: membersInput,
    schema: listMembersSchema,
    handle: async (parsed, userId) => {
      await withUser(userId, (tx) =>
        addToList(tx, userId, parsed.list_id, parsed.item_ids),
      );
      return jsonText<ListWriteResponse>({ id: parsed.list_id });
    },
  }),

  remove_from_list: defineTool({
    description: "Take items out of a list. The items themselves stay.",
    inputSchema: membersInput,
    schema: listMembersSchema,
    handle: async (parsed, userId) => {
      await withUser(userId, (tx) =>
        removeFromList(tx, userId, parsed.list_id, parsed.item_ids),
      );
      return jsonText<ListWriteResponse>({ id: parsed.list_id });
    },
  }),
};
