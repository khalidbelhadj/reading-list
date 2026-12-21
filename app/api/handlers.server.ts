// The server side of lib/api/contract.ts: one handler per route, each a thin
// call into the implementations in app/actions/*. Auth is resolved inside
// those (getCurrentUserId reads the cookie session or the bearer token), so
// every client shares one code path for url normalisation, the duplicate
// check, title fetching and the notes-to-flashcards sync.
import { getAllFlashcards } from "@/app/actions/flashcards";
import { createItem, deleteItem, updateItem } from "@/app/actions/items";
import { fetchItems } from "@/app/actions/queries";
import { rateCard } from "@/app/actions/review";
import { getSettings, updateSettings } from "@/app/actions/settings";
import { requestImageUpload } from "@/app/actions-storage.server";
import {
  type Input,
  type Output,
  type Params,
  type RouteKey,
} from "@/lib/api/contract";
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
