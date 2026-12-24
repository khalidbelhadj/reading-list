// MCP tools for flashcards. Cards live in their item's notes, so adding,
// changing and removing one rewrites its block there (lib/card-parse writes
// it) and the notes sync updates the row: agents never write card syntax.
// Cards without an item have no block and change on the row directly.
import { and, asc, eq, inArray, or, type SQL, sql } from "drizzle-orm";

import { type Tx, withUser } from "@/db";
import { flashcards, items, listItems } from "@/db/schema";
import { replaceCardInNotes, scanCards } from "@/lib/card-parse";
import { flashcardItemJoin } from "@/lib/db-helpers.server";
import { updateFlashcards } from "@/lib/flashcards.server";
import { addCardsToNotes, removeCardsFromNotes } from "@/lib/notes-ops";
import { rewriteNotes } from "@/lib/notes-write.server";
import { rateFlashcard } from "@/lib/review.server";
import { standingReviewQueue } from "@/lib/review-order";
import { ActionError } from "@/lib/safe-action";
import { mcpSearchFlashcardsSchema } from "@/lib/schemas";
import { searchFlashcards } from "@/lib/search.server";

import {
  addFlashcardsSchema,
  deleteFlashcardsSchema,
  getFlashcardsSchema,
  getReviewQueueSchema,
  rateFlashcardSchema,
  updateFlashcardSchema,
} from "./schemas";
import {
  defineTool,
  errorText,
  jsonText,
  type McpTool,
  searchErrorText,
} from "./tool";
import {
  type AddFlashcardsResponse,
  type DeleteFlashcardsResponse,
  type GetFlashcardsResponse,
  type NotesWriteResponse,
  type RateFlashcardResponse,
  type ReviewQueueResponse,
  type SearchFlashcardsResponse,
  toMcpFlashcard,
} from "./types";

const cardColumns = {
  id: flashcards.id,
  itemId: flashcards.itemId,
  front: flashcards.front,
  back: flashcards.back,
  state: flashcards.state,
  due: flashcards.due,
};

// A list's cards: its own notes' and those of the items in it.
const inThisList = (userId: string, listId: string): SQL | undefined =>
  or(
    eq(flashcards.itemId, listId),
    sql`exists (select 1 from ${listItems} where ${listItems.itemId} = ${flashcards.itemId} and ${listItems.listId} = ${listId} and ${listItems.userId} = ${userId})`,
  );

const findCards = (tx: Tx, userId: string, ids: string[]) =>
  tx
    .select({ id: flashcards.id, itemId: flashcards.itemId })
    .from(flashcards)
    .where(and(inArray(flashcards.id, ids), eq(flashcards.userId, userId)));

export const CARD_TOOLS: Record<string, McpTool> = {
  get_flashcards: defineTool({
    description:
      "Flashcards with their schedule, oldest first. Filters: item_id, state, due_before; limit (default 100, max 500).",
    inputSchema: {
      type: "object",
      properties: {
        item_id: { type: "string" },
        state: {
          type: "string",
          enum: ["new", "learning", "review", "relearning"],
        },
        due_before: { type: "string", description: "ISO 8601 timestamp." },
        limit: { type: "number" },
      },
    },
    schema: getFlashcardsSchema,
    handle: async (parsed, userId) => {
      const conditions: (SQL | undefined)[] = [
        eq(flashcards.userId, userId),
        parsed.item_id === undefined
          ? undefined
          : eq(flashcards.itemId, parsed.item_id),
        parsed.state === undefined
          ? undefined
          : eq(flashcards.state, parsed.state),
        parsed.due_before === undefined
          ? undefined
          : sql`${flashcards.due} < ${parsed.due_before}::timestamptz`,
      ];
      const cards = await withUser(userId, (tx) =>
        tx
          .select(cardColumns)
          .from(flashcards)
          .where(and(...conditions))
          .orderBy(asc(flashcards.createdAt), asc(flashcards.id))
          .limit(parsed.limit ?? 100),
      );
      return jsonText<GetFlashcardsResponse>(cards.map(toMcpFlashcard));
    },
  }),

  search_flashcards: defineTool({
    description:
      "Search flashcards by front, back and item title: space-separated words (all must match), or /regex/ for a POSIX regex. Capped at 100 results and 10s.",
    inputSchema: {
      type: "object",
      properties: {
        query: { type: "string", description: "Max 500 chars." },
      },
      required: ["query"],
    },
    schema: mcpSearchFlashcardsSchema,
    handle: async (parsed, userId) => {
      try {
        const results = await withUser(userId, (tx) =>
          searchFlashcards(tx, userId, parsed.query),
        );
        return jsonText<SearchFlashcardsResponse>({
          query: parsed.query,
          total: results.length,
          truncated: results.length === 100,
          flashcards: results,
        });
      } catch (error) {
        const message = searchErrorText(error);
        if (message) return errorText(message);
        throw error;
      }
    },
  }),

  add_flashcards: defineTool({
    description:
      "Add flashcards to an item: each { front, back } in markdown, written as card blocks at the end of its notes. Returns the new card ids. Read reading-list://docs/card-format only if you need the stored format; never write card blocks yourself.",
    inputSchema: {
      type: "object",
      properties: {
        item_id: { type: "string" },
        cards: {
          type: "array",
          items: {
            type: "object",
            properties: {
              front: { type: "string", description: "Markdown question." },
              back: { type: "string", description: "Markdown answer." },
            },
            required: ["front", "back"],
          },
        },
      },
      required: ["item_id", "cards"],
    },
    schema: addFlashcardsSchema,
    handle: async (parsed, userId) => {
      let ids: string[] = [];
      const { updatedAt } = await withUser(userId, (tx) =>
        rewriteNotes(tx, userId, parsed.item_id, (notes) => {
          const added = addCardsToNotes(notes, parsed.cards);
          ids = added.ids;
          return { ok: true, notes: added.notes };
        }),
      );
      return jsonText<AddFlashcardsResponse>({
        id: parsed.item_id,
        updatedAt,
        ids,
      });
    },
  }),

  update_flashcard: defineTool({
    description:
      "Change a flashcard's front, back or both (markdown); its block in the item's notes is rewritten and its schedule kept.",
    inputSchema: {
      type: "object",
      properties: {
        id: { type: "string", description: "The card id." },
        front: { type: "string" },
        back: { type: "string" },
      },
      required: ["id"],
    },
    schema: updateFlashcardSchema,
    handle: async (parsed, userId) => {
      const result = await withUser(userId, async (tx) => {
        const [card] = await findCards(tx, userId, [parsed.id]);
        if (!card) throw new ActionError(`Flashcard ${parsed.id} not found.`);
        if (card.itemId === null) {
          await updateFlashcards(tx, userId, [parsed]);
          return null;
        }
        const itemId = card.itemId;
        const { updatedAt } = await rewriteNotes(
          tx,
          userId,
          itemId,
          (notes) => {
            const block = scanCards(notes).find(
              (candidate) => candidate.id === parsed.id,
            );
            const rewritten =
              block &&
              replaceCardInNotes(
                notes,
                parsed.id,
                parsed.front ?? block.front,
                parsed.back ?? block.back,
              );
            return rewritten
              ? { ok: true, notes: rewritten }
              : {
                  ok: false,
                  error: `Flashcard ${parsed.id} has no block in its item's notes.`,
                };
          },
        );
        return { id: itemId, updatedAt };
      });
      return jsonText<NotesWriteResponse | { id: string }>(
        result ?? { id: parsed.id },
      );
    },
  }),

  delete_flashcards: defineTool({
    description:
      "Delete flashcards and their review history; their blocks are removed from the items' notes.",
    inputSchema: {
      type: "object",
      properties: {
        ids: { type: "array", items: { type: "string" } },
      },
      required: ["ids"],
    },
    schema: deleteFlashcardsSchema,
    handle: async (parsed, userId) => {
      const result = await withUser(userId, async (tx) => {
        const cards = await findCards(tx, userId, parsed.ids);
        const deleted: string[] = [];
        const byItem = new Map<string, string[]>();
        // Rows to delete directly: cards without an item, or without a block.
        const orphans: string[] = [];
        for (const card of cards) {
          if (card.itemId === null) orphans.push(card.id);
          else
            byItem.set(card.itemId, [
              ...(byItem.get(card.itemId) ?? []),
              card.id,
            ]);
        }
        for (const [itemId, ids] of byItem) {
          await rewriteNotes(tx, userId, itemId, (notes) => {
            const removal = removeCardsFromNotes(notes, ids);
            deleted.push(...removal.removed);
            // A row whose block had already gone from the notes: drop the
            // row directly, as the next sync would.
            orphans.push(...removal.notFound);
            return { ok: true, notes: removal.notes };
          });
        }
        if (orphans.length > 0) {
          await tx
            .delete(flashcards)
            .where(
              and(
                inArray(flashcards.id, orphans),
                eq(flashcards.userId, userId),
              ),
            );
          deleted.push(...orphans);
        }
        return deleted;
      });
      return jsonText<DeleteFlashcardsResponse>({
        deleted: result,
        notFound: parsed.ids.filter((id) => !result.includes(id)),
      });
    },
  }),

  get_review_queue: defineTool({
    description:
      "What's up for review: due and new counts, and the next cards in the order the apps deal them (mode 'due', the default, or 'new'; limit default 10). With list_id, only the cards of that list and the items in it. Quiz the user with a card's front, then record their answer with rate_flashcard.",
    inputSchema: {
      type: "object",
      properties: {
        mode: { type: "string", enum: ["due", "new"] },
        list_id: { type: "string", description: "Only cards in this list." },
        limit: { type: "number", description: "1 to 50." },
      },
    },
    schema: getReviewQueueSchema,
    handle: async (parsed, userId) => {
      const { cards, hidden } = await withUser(userId, async (tx) => ({
        cards: await tx
          .select({ ...cardColumns, itemTitle: items.title })
          .from(flashcards)
          .leftJoin(items, flashcardItemJoin(userId))
          .where(
            and(
              eq(flashcards.userId, userId),
              parsed.list_id === undefined
                ? undefined
                : inThisList(userId, parsed.list_id),
            ),
          ),
        hidden: await tx
          .select({ id: items.id })
          .from(items)
          .where(
            and(eq(items.userId, userId), eq(items.hiddenFromReview, true)),
          ),
      }));
      const hiddenIds = new Set(hidden.map((item) => item.id));
      const now = new Date().toISOString();
      const due = standingReviewQueue(cards, hiddenIds, "due", now);
      const fresh = standingReviewQueue(cards, hiddenIds, "new", now);
      const mode = parsed.mode ?? "due";
      return jsonText<ReviewQueueResponse>({
        dueCount: due.length,
        newCount: fresh.length,
        mode,
        cards: (mode === "due" ? due : fresh)
          .slice(0, parsed.limit ?? 10)
          .map((card) => ({
            ...toMcpFlashcard(card),
            itemTitle: card.itemTitle,
          })),
      });
    },
  }),

  rate_flashcard: defineTool({
    description:
      "Record how well the user recalled a card (again, hard, good, easy) and reschedule it, exactly as rating it in the apps does.",
    inputSchema: {
      type: "object",
      properties: {
        id: { type: "string", description: "The card id." },
        rating: { type: "string", enum: ["again", "hard", "good", "easy"] },
      },
      required: ["id", "rating"],
    },
    schema: rateFlashcardSchema,
    handle: async (parsed, userId) => {
      const next = await withUser(userId, (tx) =>
        rateFlashcard(tx, userId, {
          flashcardId: parsed.id,
          rating: parsed.rating,
          affectsSchedule: true,
        }),
      );
      if (!next) throw new ActionError("The card was not rescheduled.");
      return jsonText<RateFlashcardResponse>({
        id: parsed.id,
        rating: parsed.rating,
        state: next.state,
        due: next.due,
        interval: next.interval,
      });
    },
  }),
};
