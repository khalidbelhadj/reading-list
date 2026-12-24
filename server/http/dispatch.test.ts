import { describe, expect, it, mock } from "bun:test";

import { ItemConflictError, NotFoundError } from "@/lib/safe-action";
import { type Item } from "@/lib/types";

const current: Item = {
  id: "item-1",
  userId: "user-1",
  title: "Current",
  url: "",
  faviconUrl: null,
  starred: false,
  notes: "theirs",
  read: false,
  readAt: null,
  hiddenFromReview: false,
  kind: "item",
  color: null,
  position: null,
  createdAt: "2026-12-01 10:00:00.123456+00",
  updatedAt: "2026-12-14 09:00:00.654321+00",
  flashcardCount: 2,
};

const calls: unknown[] = [];

void mock.module("@/http/handlers.server", () => ({
  handlers: {
    addToList: ({ params }: { params: { listId: string; itemId: string } }) => {
      calls.push(params);
      if (params.listId === "gone") throw new NotFoundError("List not found");
      return Promise.resolve({ ok: true });
    },
    updateItem: ({ input }: { input: { notes?: string } }) => {
      calls.push(input);
      if (input.notes === "stale") throw new ItemConflictError(current);
      return Promise.resolve({
        title: null,
        updatedAt: "2026-12-14 09:30:00.1+00",
      });
    },
  },
}));

const { dispatch } = await import("@/http/dispatch.server");

const patch = (body: unknown) =>
  dispatch(
    new Request("http://localhost/api/items/item-1", {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
    }),
  );

describe("PATCH /api/items/{id} conflicts", () => {
  it("answers 409 with the current item", async () => {
    const response = await patch({
      notes: "stale",
      baseUpdatedAt: "2026-12-14T08:00:00Z",
    });
    expect(response.status).toBe(409);
    expect(await response.json()).toEqual({ error: "conflict", item: current });
  });

  it("returns the new updatedAt on success", async () => {
    const response = await patch({
      notes: "fresh",
      baseUpdatedAt: "2026-12-14 09:00:00.654321+00",
    });
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({
      title: null,
      updatedAt: "2026-12-14 09:30:00.1+00",
    });
  });

  it("rejects a malformed base before any handler runs", async () => {
    const before = calls.length;
    const response = await patch({ notes: "x", baseUpdatedAt: "yesterday" });
    expect(response.status).toBe(400);
    expect(calls.length).toBe(before);
  });
});

describe("lists", () => {
  const add = (listId: string) =>
    dispatch(
      new Request(`http://localhost/api/lists/${listId}/items/item-1`, {
        method: "POST",
      }),
    );

  it("adds an item with both ids from the path and no body", async () => {
    const response = await add("list-1");
    expect(response.status).toBe(200);
    expect(calls.at(-1)).toEqual({ listId: "list-1", itemId: "item-1" });
  });

  it("answers 404 when the list is gone, so the client drops the change", async () => {
    expect((await add("gone")).status).toBe(404);
  });

  it("refuses a colour that is not a preset", async () => {
    expect((await patch({ color: "chartreuse" })).status).toBe(400);
    expect((await patch({ color: "teal" })).status).toBe(200);
  });
});
