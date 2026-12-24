// MCP tools for items: reading, searching, creating, changing and deleting
// them, and editing their notes safely (docs/agents.md).
import { and, desc, eq, exists, type SQL, sql } from "drizzle-orm";

import { withUser } from "@/db";
import { flashcards, items, listItems } from "@/db/schema";
import { scanCards } from "@/lib/card-parse";
import {
  createItems as createItemsLib,
  deleteItems as deleteItemsLib,
  findItemsByUrl,
  updateItemWithCardSync,
} from "@/lib/items.server";
import { getItemsInList, getLists, getListsOfItem } from "@/lib/lists.server";
import { appendToNotes, applyNoteEdits } from "@/lib/notes-ops";
import { getLinkedFrom, rewriteNotes } from "@/lib/notes-write.server";
import { ActionError, ItemConflictError } from "@/lib/safe-action";
import {
  mcpCreateItemsSchema,
  mcpDeleteItemsSchema,
  mcpSearchItemsSchema,
} from "@/lib/schemas";
import { normalizeUrl } from "@/lib/url";

import {
  appendToNotesSchema,
  editItemNotesSchema,
  getItemSchema,
  getItemsSchema,
  updateItemsSchema,
} from "./schemas";
import { searchMcpItems } from "./search";
import {
  defineTool,
  errorText,
  jsonText,
  type McpTool,
  searchErrorText,
  text,
} from "./tool";
import {
  type CreateItemsResponse,
  type DeleteItemsResponse,
  type GetItemResponse,
  type GetItemsResponse,
  type NotesWriteResponse,
  type SearchItemsResponse,
  toMcpFlashcard,
  toMcpItemDetail,
  type UpdateItemsResponse,
} from "./types";

const NOTES_DESCRIPTION =
  "Markdown. Replaces the whole notes, so prefer edit_item_notes or append_to_notes. Don't write flashcard blocks here; use the card tools.";

const itemFilters = (
  userId: string,
  filters: {
    starred?: boolean;
    read?: boolean;
    hidden_from_review?: boolean;
    has_cards?: boolean;
    list_id?: string;
    created_after?: string;
    created_before?: string;
  },
): SQL | undefined => {
  const hasCards = exists(
    sql`(select 1 from ${flashcards} where ${flashcards.itemId} = ${items.id} and ${flashcards.userId} = ${userId})`,
  );
  const conditions: (SQL | undefined)[] = [
    eq(items.userId, userId),
    // Lists are items too; get_lists has them.
    eq(items.kind, "item"),
    filters.list_id === undefined
      ? undefined
      : exists(
          sql`(select 1 from ${listItems} where ${listItems.itemId} = ${items.id} and ${listItems.listId} = ${filters.list_id} and ${listItems.userId} = ${userId})`,
        ),
    filters.starred === undefined
      ? undefined
      : eq(items.starred, filters.starred),
    filters.read === undefined ? undefined : eq(items.read, filters.read),
    filters.hidden_from_review === undefined
      ? undefined
      : eq(items.hiddenFromReview, filters.hidden_from_review),
    filters.has_cards === undefined
      ? undefined
      : filters.has_cards
        ? hasCards
        : sql`not ${hasCards}`,
    filters.created_after === undefined
      ? undefined
      : sql`${items.createdAt} >= ${filters.created_after}::timestamptz`,
    filters.created_before === undefined
      ? undefined
      : sql`${items.createdAt} < ${filters.created_before}::timestamptz`,
  ];
  return and(...conditions);
};

// An item in the list's shape: everything but the (large) preview image.
const listColumns = {
  id: items.id,
  userId: items.userId,
  title: items.title,
  url: items.url,
  faviconUrl: items.faviconUrl,
  starred: items.starred,
  notes: items.notes,
  read: items.read,
  readAt: items.readAt,
  hiddenFromReview: items.hiddenFromReview,
  kind: items.kind,
  createdAt: items.createdAt,
  updatedAt: items.updatedAt,
};

const notesWritten = (id: string, updatedAt: string) =>
  jsonText<NotesWriteResponse>({ id, updatedAt });

export const ITEM_TOOLS: Record<string, McpTool> = {
  get_items: defineTool({
    description:
      "List items, newest first, with optional filters. To find items by content, use search_items instead. Each item has its updatedAt. The person's lists are not included; use get_lists.",
    inputSchema: {
      type: "object",
      properties: {
        starred: { type: "boolean" },
        read: { type: "boolean" },
        hidden_from_review: { type: "boolean" },
        has_cards: {
          type: "boolean",
          description: "Only items with (true) or without (false) flashcards.",
        },
        list_id: { type: "string", description: "Only items in this list." },
        created_after: {
          type: "string",
          description: "ISO 8601 timestamp (inclusive).",
        },
        created_before: {
          type: "string",
          description: "ISO 8601 timestamp (exclusive).",
        },
        limit: { type: "number", description: "1 to 100." },
        offset: { type: "number", default: 0 },
      },
    },
    schema: getItemsSchema,
    handle: async (parsed, userId) => {
      const offset = parsed.offset ?? 0;
      const where = itemFilters(userId, parsed);
      const [rows, [count]] = await withUser(userId, (tx) =>
        Promise.all([
          // A core select: the relational API would re-alias the
          // has_cards subquery's columns to the items table.
          tx
            .select(listColumns)
            .from(items)
            .where(where)
            .orderBy(desc(items.createdAt), items.id)
            .offset(offset)
            .limit(parsed.limit ?? 100),
          tx
            .select({ total: sql<number>`count(*)::int` })
            .from(items)
            .where(where),
        ]),
      );
      return jsonText<GetItemsResponse>({
        items: rows.map(toMcpItemDetail),
        total: count?.total ?? 0,
        offset,
        limit: parsed.limit ?? null,
      });
    },
  }),

  get_item: defineTool({
    description:
      "One item by id or url: its fields, updatedAt (the base for a notes change), its flashcards, linkedFrom (items whose notes link to it) and the lists it is in. A list is an item too: with a list's id this gives its notes, its cards and the items in it.",
    inputSchema: {
      type: "object",
      properties: {
        id: { type: "string", description: "The item id." },
        url: { type: "string", description: "The item's url." },
      },
    },
    schema: getItemSchema,
    handle: async (parsed, userId) => {
      const result = await withUser(userId, async (tx) => {
        const url = parsed.url ? (normalizeUrl(parsed.url) ?? parsed.url) : "";
        const item = await tx.query.items.findFirst({
          where: and(
            eq(items.userId, userId),
            parsed.id
              ? eq(items.id, parsed.id)
              : sql`${items.url} in (${url}, ${parsed.url ?? ""})`,
          ),
        });
        if (!item) return null;
        const [cards, linkedFrom, lists, members] = await Promise.all([
          tx
            .select({
              id: flashcards.id,
              itemId: flashcards.itemId,
              front: flashcards.front,
              back: flashcards.back,
              state: flashcards.state,
              due: flashcards.due,
            })
            .from(flashcards)
            .where(
              and(
                eq(flashcards.itemId, item.id),
                eq(flashcards.userId, userId),
              ),
            )
            .orderBy(flashcards.createdAt),
          getLinkedFrom(tx, userId, item.id),
          getListsOfItem(tx, userId, item.id),
          item.kind === "list" ? getItemsInList(tx, userId, item.id) : null,
        ]);
        // In the order they appear in the notes.
        const order = scanCards(item.notes ?? "").map((block) => block.id);
        cards.sort((a, b) => order.indexOf(a.id) - order.indexOf(b.id));
        return { item, cards, linkedFrom, lists, members };
      });
      if (!result) return text("Not found");
      return jsonText<GetItemResponse>({
        ...toMcpItemDetail(result.item),
        flashcards: result.cards.map(toMcpFlashcard),
        linkedFrom: result.linkedFrom,
        lists: result.lists,
        ...(result.members && { items: result.members }),
      });
    },
  }),

  search_items: defineTool({
    description:
      "Find items and lists (see kind) by content: a POSIX regex (case-insensitive by default) over title, url and notes, which include the flashcards' text. Returns matchedIn per item. Capped at 100 results and 10s.",
    inputSchema: {
      type: "object",
      properties: {
        pattern: {
          type: "string",
          description:
            "POSIX regular expression, e.g. 'rust', '^https://github\\.com/', '\\bauth(entication)?\\b'. Max 500 chars.",
        },
        caseSensitive: { type: "boolean", default: false },
      },
      required: ["pattern"],
    },
    schema: mcpSearchItemsSchema,
    handle: async (parsed, userId) => {
      const caseSensitive = parsed.caseSensitive ?? false;
      try {
        const results = await withUser(userId, (tx) =>
          searchMcpItems(tx, userId, parsed.pattern, { caseSensitive }),
        );
        return jsonText<SearchItemsResponse>({
          pattern: parsed.pattern,
          caseSensitive,
          total: results.length,
          truncated: results.length === 100,
          items: results,
        });
      } catch (error) {
        const message = searchErrorText(error);
        if (message) return errorText(message);
        throw error;
      }
    },
  }),

  create_items: defineTool({
    description:
      "Add items (title, url, optional notes, starred, read); the first becomes the top of the list. A URL already in the list is skipped and reported under existing (with its id) unless allow_duplicates is true. Card blocks in notes become flashcards. Returns the new ids.",
    inputSchema: {
      type: "object",
      properties: {
        items: {
          type: "array",
          items: {
            type: "object",
            properties: {
              title: { type: "string" },
              url: { type: "string" },
              notes: {
                type: "string",
                description: "Markdown; card blocks become flashcards.",
              },
              starred: { type: "boolean" },
              read: { type: "boolean" },
            },
            required: ["title", "url"],
          },
        },
        allow_duplicates: {
          type: "boolean",
          description: "Create items even when their URL is already saved.",
        },
      },
      required: ["items"],
    },
    schema: mcpCreateItemsSchema,
    handle: async (parsed, userId) =>
      jsonText<CreateItemsResponse>(
        await withUser(userId, async (tx) => {
          const existing = parsed.allow_duplicates
            ? []
            : await findItemsByUrl(
                tx,
                userId,
                parsed.items.map((item) => item.url),
              );
          const existingUrls = new Set(existing.map((item) => item.url));
          const fresh = parsed.items.filter(
            (item) => !existingUrls.has(normalizeUrl(item.url) ?? item.url),
          );
          const ids = await createItemsLib(tx, userId, fresh);
          return { ids, existing };
        }),
      ),
  }),

  update_items: defineTool({
    description:
      "Change fields on one or more items, all or nothing. Replacing notes requires base_updated_at (the item's updatedAt from get_item) and fails if the item changed since; prefer edit_item_notes or append_to_notes, which need no base. Returns each item's new updatedAt.",
    inputSchema: {
      type: "object",
      properties: {
        items: {
          type: "array",
          items: {
            type: "object",
            properties: {
              id: { type: "string" },
              title: { type: "string" },
              url: { type: "string" },
              notes: { type: "string", description: NOTES_DESCRIPTION },
              starred: { type: "boolean" },
              read: { type: "boolean" },
              hidden_from_review: { type: "boolean" },
              base_updated_at: {
                type: "string",
                description:
                  "The item's updatedAt when you read it. Required with notes.",
              },
            },
            required: ["id"],
          },
        },
      },
      required: ["items"],
    },
    schema: updateItemsSchema,
    handle: async (parsed, userId) => {
      const missingBase = parsed.items.find(
        (update) =>
          update.notes !== undefined && update.base_updated_at === undefined,
      );
      if (missingBase) {
        return errorText(
          `Item ${missingBase.id}: changing notes needs base_updated_at (its updatedAt from get_item). Or use edit_item_notes / append_to_notes. Nothing was saved.`,
        );
      }
      try {
        const result = await withUser(userId, async (tx) => {
          const response: UpdateItemsResponse = {
            updated: 0,
            notFound: [],
            updatedAt: {},
          };
          for (const update of parsed.items) {
            const {
              id,
              base_updated_at: baseUpdatedAt,
              hidden_from_review: hiddenFromReview,
              ...fields
            } = update;
            const found = await updateItemWithCardSync(
              tx,
              userId,
              id,
              { ...fields, hiddenFromReview },
              { baseUpdatedAt },
            );
            if (!found) {
              response.notFound.push(id);
              continue;
            }
            response.updated++;
            const [row] = await tx
              .select({ updatedAt: items.updatedAt })
              .from(items)
              .where(and(eq(items.id, id), eq(items.userId, userId)));
            if (row) response.updatedAt[id] = row.updatedAt;
          }
          return response;
        });
        return jsonText<UpdateItemsResponse>(result);
      } catch (error) {
        if (!(error instanceof ItemConflictError)) throw error;
        return errorText(
          `Conflict: item ${error.item.id} changed after base_updated_at (its updatedAt is now ${error.item.updatedAt}). Nothing was saved. Re-read it, reapply your change to the current notes and retry with the new base, or use edit_item_notes. Current item:\n${JSON.stringify(toMcpItemDetail(error.item), null, 2)}`,
        );
      }
    },
  }),

  edit_item_notes: defineTool({
    description:
      "Edit an item's notes by exact-match replacement: edits apply in order, all or nothing, and each old_text must match the notes exactly once (copy it from get_item, whitespace included). Use this, not update_items, to change notes. Card blocks can't be edited here; use the card tools. Returns the new updatedAt.",
    inputSchema: {
      type: "object",
      properties: {
        item_id: { type: "string" },
        edits: {
          type: "array",
          items: {
            type: "object",
            properties: {
              old_text: {
                type: "string",
                description: "Exact text to replace; must occur once.",
              },
              new_text: {
                type: "string",
                description: "Replacement (empty to delete).",
              },
            },
            required: ["old_text", "new_text"],
          },
        },
      },
      required: ["item_id", "edits"],
    },
    schema: editItemNotesSchema,
    handle: async (parsed, userId) => {
      const edits = parsed.edits.map((edit) => ({
        oldText: edit.old_text,
        newText: edit.new_text,
      }));
      const { updatedAt } = await withUser(userId, (tx) =>
        rewriteNotes(tx, userId, parsed.item_id, (notes) =>
          applyNoteEdits(notes, edits),
        ),
      );
      return notesWritten(parsed.item_id, updatedAt);
    },
  }),

  append_to_notes: defineTool({
    description:
      "Add markdown to the end of an item's notes, after a blank line. For flashcards use add_flashcards. To link another item, write [title](readinglist://item/<id>). Returns the new updatedAt.",
    inputSchema: {
      type: "object",
      properties: {
        item_id: { type: "string" },
        text: { type: "string", description: "Markdown to add." },
      },
      required: ["item_id", "text"],
    },
    schema: appendToNotesSchema,
    handle: async (parsed, userId) => {
      const { updatedAt } = await withUser(userId, (tx) =>
        rewriteNotes(tx, userId, parsed.item_id, (notes) =>
          appendToNotes(notes, parsed.text),
        ),
      );
      return notesWritten(parsed.item_id, updatedAt);
    },
  }),

  delete_items: defineTool({
    description:
      "Delete items and their flashcards. This can't be undone. Not for lists; use delete_list.",
    inputSchema: {
      type: "object",
      properties: {
        ids: { type: "array", items: { type: "string" } },
      },
      required: ["ids"],
    },
    schema: mcpDeleteItemsSchema,
    handle: async (parsed, userId) => {
      const result = await withUser(userId, async (tx) => {
        const lists = (await getLists(tx, userId)).filter((list) =>
          parsed.ids.includes(list.id),
        );
        if (lists.length > 0) {
          throw new ActionError(
            `These are lists, not items: ${lists.map((list) => `${list.id} (${list.title})`).join(", ")}. Use delete_list. Nothing was deleted.`,
          );
        }
        return deleteItemsLib(tx, userId, parsed.ids);
      });
      return jsonText<DeleteItemsResponse>({
        deleted: result.deleted.length,
        notFound: result.notFound,
      });
    },
  }),
};
