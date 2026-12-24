// The server side of http/contract.ts: one handler per route, each a thin
// call into the implementations next to it in http/. Auth is resolved inside
// those (getCurrentUserId reads the cookie session or the bearer token), so
// every client shares one code path for url normalisation, the duplicate
// check, title fetching and the notes-to-flashcards sync.
import {
  type Input,
  type Output,
  type Params,
  type RouteKey,
} from "@/http/contract";
import { getAllFlashcards } from "@/http/flashcards";
import { requestImageUpload } from "@/http/image-upload.server";
import { createItem, createList, deleteItem, updateItem } from "@/http/items";
import { addToList, fetchListItems, removeFromList } from "@/http/lists";
import { fetchItems } from "@/http/queries";
import { rateCard } from "@/http/review";
import { getSettings, updateSettings } from "@/http/settings";
import { fetchPageTitleForUrl } from "@/lib/page-title.server";

type HandlerContext<K extends RouteKey> = {
  params: Params<K>;
  input: Input<K>;
  request: Request;
};

export type Handlers = {
  [K in RouteKey]: (context: HandlerContext<K>) => Promise<Output<K>>;
};

export const handlers: Handlers = {
  listItems: () => fetchItems(),

  createItem: async ({ input }) => {
    if (input.kind === "list") {
      const { id, notes, color, position } = input;
      const title = input.title?.trim() ?? "";
      const list = await createList({ id, title, notes, color, position });
      return list.ok ? { ...list, title } : list;
    }
    const url = input.url ?? "";
    let title = input.title?.trim() ?? "";
    if (!title && url)
      title = ((await fetchPageTitleForUrl(url)) ?? url).slice(0, 500);
    const result = await createItem(
      title,
      url,
      input.faviconUrl,
      input.notes,
      input.id,
      input.allowDuplicateUrl,
    );
    return result.ok ? { ...result, title } : result;
  },

  updateItem: async ({ params, input }) => {
    const { refreshTitle, baseUpdatedAt, ...fields } = input;
    // A new url can bring the page's title along, while the caller says the
    // item's own title is still a placeholder.
    if (refreshTitle && fields.url) {
      const fetched = (await fetchPageTitleForUrl(fields.url))?.trim();
      if (fetched) fields.title = fetched.slice(0, 500);
    }
    const { updatedAt } = await updateItem(params.id, fields, baseUpdatedAt);
    return { title: fields.title ?? null, updatedAt };
  },

  deleteItem: async ({ params }) => {
    await deleteItem(params.id);
    return { ok: true };
  },

  listListItems: () => fetchListItems(),

  addToList: async ({ params }) => {
    await addToList(params.listId, params.itemId);
    return { ok: true };
  },

  removeFromList: async ({ params }) => {
    await removeFromList(params.listId, params.itemId);
    return { ok: true };
  },

  listFlashcards: () => getAllFlashcards(),

  rateCard: async ({ params, input }) => {
    await rateCard({ flashcardId: params.id, ...input });
    return { ok: true };
  },

  getSettings: () => getSettings(),

  updateSettings: async ({ input }) => {
    await updateSettings(input);
    return { ok: true };
  },

  requestImageUpload: ({ input }) => requestImageUpload(input),
};
