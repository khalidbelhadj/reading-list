// Input schemas of the MCP tools added for agents (docs/agents.md). The
// older tools' schemas live in lib/schemas.ts. Argument names are snake_case,
// as agents see them.
import { z } from "zod";

import { timestampSchema } from "@/lib/api/contract";
import {
  flashcardTextSchema,
  idSchema,
  notesSchema,
  titleSchema,
  urlSchema,
} from "@/lib/schemas";

export const getItemsSchema = z.object({
  starred: z.boolean().optional(),
  read: z.boolean().optional(),
  hidden_from_review: z.boolean().optional(),
  has_cards: z.boolean().optional(),
  created_after: timestampSchema.optional(),
  created_before: timestampSchema.optional(),
  limit: z.number().int().min(1).max(100).optional(),
  offset: z.number().int().min(0).optional(),
});

export const getItemSchema = z
  .object({ url: urlSchema.optional(), id: idSchema.optional() })
  .refine((data) => data.url || data.id, {
    message: "Give either 'id' or 'url'.",
  });

export const updateItemsSchema = z.object({
  items: z
    .array(
      z.object({
        id: idSchema,
        title: titleSchema.optional(),
        url: urlSchema.optional(),
        notes: notesSchema.optional(),
        starred: z.boolean().optional(),
        read: z.boolean().optional(),
        hidden_from_review: z.boolean().optional(),
        base_updated_at: timestampSchema.optional(),
      }),
    )
    .min(1, "Must provide at least one item")
    .max(50, "Cannot update more than 50 items at once"),
});

export const editItemNotesSchema = z.object({
  item_id: idSchema,
  edits: z
    .array(z.object({ old_text: z.string(), new_text: z.string() }))
    .min(1, "Give at least one edit")
    .max(50, "At most 50 edits at once"),
});

export const appendToNotesSchema = z.object({
  item_id: idSchema,
  text: notesSchema.min(1, "Nothing to append"),
});

export const getFlashcardsSchema = z
  .object({
    item_id: idSchema.optional(),
    // The original argument name, still accepted.
    itemId: idSchema.optional(),
    state: z.enum(["new", "learning", "review", "relearning"]).optional(),
    due_before: timestampSchema.optional(),
    limit: z.number().int().min(1).max(500).optional(),
  })
  .transform(({ itemId, item_id, ...rest }) => ({
    ...rest,
    item_id: item_id ?? itemId,
  }));

const cardSideSchema = flashcardTextSchema;

export const addFlashcardsSchema = z.object({
  item_id: idSchema,
  cards: z
    .array(
      z.object({
        front: cardSideSchema.refine((side) => side.trim() !== "", {
          message: "A card's front must not be empty",
        }),
        back: cardSideSchema,
      }),
    )
    .min(1, "Give at least one card")
    .max(50, "At most 50 cards at once"),
});

export const updateFlashcardSchema = z
  .object({
    id: idSchema,
    front: cardSideSchema.optional(),
    back: cardSideSchema.optional(),
  })
  .refine((data) => data.front !== undefined || data.back !== undefined, {
    message: "Give 'front', 'back' or both.",
  });

export const deleteFlashcardsSchema = z.object({
  ids: z
    .array(idSchema)
    .min(1, "Give at least one card id")
    .max(100, "At most 100 cards at once"),
});

export const getReviewQueueSchema = z.object({
  mode: z.enum(["due", "new"]).optional(),
  limit: z.number().int().min(1).max(50).optional(),
});

export const rateFlashcardSchema = z.object({
  id: idSchema,
  rating: z.enum(["again", "hard", "good", "easy"], {
    message: "Rating must be again, hard, good or easy",
  }),
});
