import { z } from "zod";

import { LIST_COLORS } from "@/lib/lists";
import { settingsPatchSchema, settingsSchema } from "@/lib/settings";
import type { Item } from "@/lib/types";

// The HTTP API the Mac and iPhone apps sync through, defined once. The apps
// use the client generated from the OpenAPI document scripts/gen-openapi.ts
// derives from this table; the server side is http/handlers.server.ts,
// dispatched by app/routes/api.$.ts.
//
// This module is client-safe: zod and types only.

export type Method = "GET" | "POST" | "PATCH" | "DELETE";

// A route's exact shape: `params` and `input` exist only when the route
// declares them, so call sites and handlers know statically which routes
// take arguments.
export type RouteDefinition<
  P extends z.ZodType | undefined,
  I extends z.ZodType | undefined,
  O extends z.ZodType,
> = {
  method: Method;
  /** Absolute path; `{name}` marks a path parameter. */
  path: string;
  summary: string;
  output: O;
  /** The body of a 409 response, for routes that can answer one. */
  conflict?: z.ZodType;
} & ([P] extends [z.ZodType] ? { params: P } : { params?: undefined }) &
  ([I] extends [z.ZodType] ? { input: I } : { input?: undefined });

const route = <
  P extends z.ZodType | undefined = undefined,
  I extends z.ZodType | undefined = undefined,
  O extends z.ZodType = z.ZodType,
>(definition: {
  method: Method;
  path: string;
  summary: string;
  params?: P;
  input?: I;
  output: O;
  conflict?: z.ZodType;
}) => definition as RouteDefinition<P, I, O>;

// --- shared fields (lib/schemas.ts keeps the action-level ones) ---

const idSchema = z.string().min(1, "ID must not be empty");
const titleSchema = z.string().max(500, "Title must be under 500 characters");
const httpUrlSchema = z
  .string()
  .max(2048, "URL must be under 2048 characters")
  .refine((s) => /^https?:\/\//i.test(s), "URL must use http or https");
// Items can exist without a link: empty means none.
const optionalUrlSchema = z
  .string()
  .max(2048, "URL must be under 2048 characters")
  .refine(
    (s) => s === "" || /^https?:\/\//i.test(s),
    "URL must use http or https",
  );
const notesSchema = z
  .string()
  .max(100000, "Notes must be under 100,000 characters");
const kindSchema = z.enum(["item", "list"]);
const listColorSchema = z.enum(LIST_COLORS);
const idParams = z.object({ id: idSchema });
const membershipParams = z.object({ listId: idSchema, itemId: idSchema });
const okSchema = z.object({ ok: z.literal(true) });

// --- resources ---

export const itemSchema = z.object({
  id: z.string(),
  userId: z.string(),
  title: z.string(),
  url: z.string(),
  faviconUrl: z.string().nullable(),
  starred: z.boolean(),
  notes: z.string().nullable(),
  read: z.boolean(),
  readAt: z.string().nullable(),
  hiddenFromReview: z.boolean(),
  // A list is an item that other items are in (docs/lists.md).
  kind: kindSchema,
  // Lists only. A plain string, so an app from before a new preset still
  // reads the list.
  color: z.string().nullable(),
  position: z.number().nullable(),
  createdAt: z.string(),
  updatedAt: z.string(),
  flashcardCount: z.number().int(),
});

// The schema is the wire shape; lib/types.ts is the app's. Keep them
// assignable both ways so a drift fails the type check here.
const itemFromWire: Item = {} as z.infer<typeof itemSchema>;
const itemToWire: z.infer<typeof itemSchema> = {} as Item;
void itemFromWire;
void itemToWire;

export const flashcardSchema = z.object({
  id: z.string(),
  front: z.string(),
  back: z.string(),
  state: z.string(),
  due: z.string(),
  interval: z.number().int(),
  easeFactor: z.number(),
  reps: z.number().int(),
  lapses: z.number().int(),
  itemId: z.string().nullable(),
  itemTitle: z.string().nullable(),
  itemUrl: z.string().nullable(),
  itemFaviconUrl: z.string().nullable(),
  createdAt: z.string(),
  updatedAt: z.string(),
});

/** An item being in a list. */
export const listItemSchema = z.object({
  listId: z.string(),
  itemId: z.string(),
});

export const createdItemSchema = z.object({
  ok: z.literal(true),
  itemId: z.string(),
  title: z.string(),
});
// The url is already saved: the existing item, so the client can offer it.
export const duplicateItemSchema = z.object({
  ok: z.literal(false),
  duplicate: z.object({
    id: z.string(),
    title: z.string(),
    url: z.string(),
    faviconUrl: z.string().nullable(),
  }),
});
export const createItemResultSchema = z.discriminatedUnion("ok", [
  createdItemSchema,
  duplicateItemSchema,
]);

// An instant as the API writes it (ISO 8601, or Postgres's own text form).
export const timestampSchema = z
  .string()
  .regex(
    /^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2}(\.\d{1,9})?)?(Z|[+-]\d{2}(:?\d{2})?)$/,
    "Expected an ISO 8601 timestamp with a time zone",
  );

export const updateItemFieldsSchema = z.object({
  title: titleSchema.optional(),
  url: optionalUrlSchema.optional(),
  faviconUrl: httpUrlSchema.optional(),
  starred: z.boolean().optional(),
  notes: notesSchema.optional(),
  read: z.boolean().optional(),
  hiddenFromReview: z.boolean().optional(),
  // A list's colour and its place among the lists. Changing only these
  // leaves updatedAt alone.
  color: listColorSchema.optional(),
  position: z.number().optional(),
  // With a new url, fetch the page's title too (while the item's own title is
  // still a placeholder, the caller decides).
  refreshTitle: z.boolean().optional(),
  // The item's updatedAt when the client read it. With a notes change, the
  // write is refused with a 409 (and the current item) if the item has been
  // written since. Without it, the last write wins.
  baseUpdatedAt: timestampSchema.optional(),
});

export const updatedItemSchema = z.object({
  title: z.string().nullable(),
  // The item's updatedAt after the write (null: no such item). The base for
  // the next notes save.
  updatedAt: z.string().nullable(),
});

export const itemConflictSchema = z.object({
  error: z.literal("conflict"),
  item: itemSchema,
});

// --- the routes ---

export const contract = {
  listItems: route({
    method: "GET",
    path: "/api/items",
    summary:
      "Every item of the signed-in user, lists included, newest first, with its flashcard count.",
    output: z.array(itemSchema),
  }),
  createItem: route({
    method: "POST",
    path: "/api/items",
    summary:
      "Create an item, or a list (which has no url; without a colour or position it gets the least used one and goes last). The id may be chosen by the client; without a title, one is fetched from the page.",
    input: z.object({
      id: idSchema.optional(),
      title: titleSchema.optional(),
      url: optionalUrlSchema.optional(),
      faviconUrl: httpUrlSchema.optional(),
      notes: notesSchema.optional(),
      allowDuplicateUrl: z.boolean().optional(),
      kind: kindSchema.optional(),
      color: listColorSchema.optional(),
      position: z.number().optional(),
    }),
    output: createItemResultSchema,
  }),
  updateItem: route({
    method: "PATCH",
    path: "/api/items/{id}",
    summary:
      "Update an item's fields. Notes are reconciled into flashcards; urls are normalised. With baseUpdatedAt, a notes change to an item written since then answers 409 with the current item.",
    params: idParams,
    input: updateItemFieldsSchema,
    output: updatedItemSchema,
    conflict: itemConflictSchema,
  }),
  deleteItem: route({
    method: "DELETE",
    path: "/api/items/{id}",
    summary:
      "Delete an item and its flashcards. The items in a deleted list stay.",
    params: idParams,
    output: okSchema,
  }),
  listListItems: route({
    method: "GET",
    path: "/api/list-items",
    summary: "Which items are in which lists.",
    output: z.array(listItemSchema),
  }),
  addToList: route({
    method: "POST",
    path: "/api/lists/{listId}/items/{itemId}",
    summary:
      "Put an item in a list. Repeating it is harmless; 404 when either is gone.",
    params: membershipParams,
    output: okSchema,
  }),
  removeFromList: route({
    method: "DELETE",
    path: "/api/lists/{listId}/items/{itemId}",
    summary: "Take an item out of a list. Repeating it is harmless.",
    params: membershipParams,
    output: okSchema,
  }),
  listFlashcards: route({
    method: "GET",
    path: "/api/flashcards",
    summary: "Every flashcard with its scheduling state and its item.",
    output: z.array(flashcardSchema),
  }),
  rateCard: route({
    method: "POST",
    path: "/api/flashcards/{id}/rate",
    summary: "Rate a card; reschedules it unless this is a cram pass.",
    params: idParams,
    input: z.object({
      rating: z.enum(["again", "hard", "good", "easy"]),
      affectsSchedule: z.boolean(),
    }),
    output: okSchema,
  }),
  getSettings: route({
    method: "GET",
    path: "/api/settings",
    summary: "The user's settings.",
    output: settingsSchema,
  }),
  updateSettings: route({
    method: "PATCH",
    path: "/api/settings",
    summary: "Merge a settings patch.",
    input: settingsPatchSchema,
    output: okSchema,
  }),
  requestImageUpload: route({
    method: "POST",
    path: "/api/storage/uploads",
    summary:
      "A one-shot signed upload url for a note image, and the src to embed.",
    input: z.object({
      contentType: z.string(),
      size: z.number().int().positive(),
    }),
    output: z.object({ uploadUrl: z.string(), src: z.string() }),
  }),
} as const;

type Contract = typeof contract;
export type RouteKey = keyof Contract;

export type Params<K extends RouteKey> = Contract[K] extends {
  params: infer P extends z.ZodType;
}
  ? z.infer<P>
  : undefined;
export type Input<K extends RouteKey> = Contract[K] extends {
  input: infer I extends z.ZodType;
}
  ? z.infer<I>
  : undefined;
export type Output<K extends RouteKey> = z.infer<Contract[K]["output"]>;
