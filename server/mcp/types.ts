/**
 * MCP response types.
 *
 * These describe the wire shape returned to MCP clients. They are intentionally
 * decoupled from the database schema — the agent only sees what we choose to
 * expose. Adding or removing a field here is a deliberate API surface change.
 */

export type McpItem = {
  id: string;
  // "list": other items are in it (get_lists, add_to_list).
  kind: "item" | "list";
  title: string;
  url: string;
  notes: string | null;
  starred: boolean;
  read: boolean;
  createdAt: string;
};

// An item with what an agent needs to write it safely: updatedAt is the base
// for a notes change in update_items.
export type McpItemDetail = McpItem & {
  hiddenFromReview: boolean;
  updatedAt: string;
};

export const toMcpItemDetail = (
  item: ItemSource & { hiddenFromReview: boolean; updatedAt: string },
): McpItemDetail => ({
  ...toMcpItem(item),
  hiddenFromReview: item.hiddenFromReview,
  updatedAt: item.updatedAt,
});

export type McpSearchMatch = "title" | "url" | "notes";

export type McpSearchItem = McpItem & {
  matchedIn: McpSearchMatch[];
};

export type McpFlashcard = {
  id: string;
  itemId: string | null;
  front: string;
  back: string;
  state: string;
  due: string;
};

type ItemSource = {
  id: string;
  kind: "item" | "list";
  title: string;
  url: string;
  notes: string | null;
  starred: boolean;
  read: boolean;
  createdAt: string;
};

const toMcpItem = (item: ItemSource): McpItem => ({
  id: item.id,
  kind: item.kind,
  title: item.title,
  url: item.url,
  notes: item.notes,
  starred: item.starred,
  read: item.read,
  createdAt: item.createdAt,
});

export const toMcpSearchItem = (
  item: ItemSource,
  matchedIn: McpSearchMatch[],
): McpSearchItem => ({
  ...toMcpItem(item),
  matchedIn,
});

type FlashcardSource = {
  id: string;
  itemId: string | null;
  front: string;
  back: string;
  state: string;
  due: string;
};

export const toMcpFlashcard = (card: FlashcardSource): McpFlashcard => ({
  id: card.id,
  itemId: card.itemId,
  front: card.front,
  back: card.back,
  state: card.state,
  due: card.due,
});

/**
 * Per-tool response types. Each MCP tool serializes one of these as JSON.
 *
 * Error / not-found cases are returned as plain text (not JSON) and are not
 * represented here — the types describe successful response shapes only.
 */

export type GetItemsResponse = {
  items: McpItemDetail[];
  total: number;
  offset: number;
  limit: number | null;
};

export type GetItemResponse = McpItemDetail & {
  flashcards: McpFlashcard[];
  // Items whose notes link here (readinglist://item/<id>).
  linkedFrom: McpItemRef[];
  // The lists it is in; for a list, the items in it.
  lists: McpItemRef[];
  items?: McpItemRef[];
};

type McpItemRef = { id: string; title: string };

export type GetListsResponse = {
  id: string;
  title: string;
  color: string | null;
  starred: boolean;
  itemCount: number;
  updatedAt: string;
}[];

export type ListWriteResponse = { id: string };

export type NotesWriteResponse = { id: string; updatedAt: string };

export type AddFlashcardsResponse = NotesWriteResponse & { ids: string[] };

export type DeleteFlashcardsResponse = {
  deleted: string[];
  notFound: string[];
};

type McpQueueCard = McpFlashcard & { itemTitle: string | null };

export type ReviewQueueResponse = {
  dueCount: number;
  newCount: number;
  mode: "due" | "new";
  cards: McpQueueCard[];
};

export type RateFlashcardResponse = {
  id: string;
  rating: string;
  state: string;
  due: string;
  interval: number;
};

export type SearchItemsResponse = {
  pattern: string;
  caseSensitive: boolean;
  total: number;
  truncated: boolean;
  items: McpSearchItem[];
};

export type CreateItemsResponse = {
  // Ids of the items created, in input order.
  ids: string[];
  // Inputs skipped because an item with the same URL already exists.
  existing: { url: string; id: string; title: string }[];
};

export type UpdateItemsResponse = {
  updated: number;
  notFound: string[];
  // The new updatedAt of each updated item, the base for its next change.
  updatedAt: Record<string, string>;
};

export type DeleteItemsResponse = {
  deleted: number;
  notFound: string[];
};

export type GetFlashcardsResponse = McpFlashcard[];

export type SearchFlashcardsResponse = {
  query: string;
  total: number;
  truncated: boolean;
  flashcards: Array<{
    id: string;
    itemId: string | null;
    front: string;
    back: string;
    state: string;
    due: string;
    itemTitle: string | null;
    matchedIn: ("front" | "back" | "item_title")[];
  }>;
};
