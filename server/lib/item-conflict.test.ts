import { describe, expect, it, mock } from "bun:test";

// `@/db` opens a postgres client at import time; these tests drive the code
// with a fake transaction instead.
void mock.module("@/db", () => ({ db: {} }));

import { updateItemFieldsSchema } from "@/http/contract";
import { updateItemWithCardSync } from "@/lib/items.server";
import { ItemConflictError } from "@/lib/safe-action";
import { type Item } from "@/lib/types";

const current: Omit<Item, "flashcardCount"> = {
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
};

// Answers the base check with `unchanged`, records writes. The select chain
// serves three shapes: the base check (`.for`), the ownership check, and the
// flashcards read (which resolves to rows).
const makeTx = (unchanged: boolean) => {
  const record = { updates: [] as unknown[], baseChecks: 0 };
  const chain = (rows: unknown[]) => {
    const result = Promise.resolve(rows) as Promise<unknown[]> & {
      for: () => Promise<unknown[]>;
    };
    result.for = () => {
      record.baseChecks++;
      return Promise.resolve([{ unchanged }]);
    };
    return result;
  };
  const tx = {
    select: () => ({
      from: () => ({ where: () => chain([{ id: "item-1", count: 0 }]) }),
    }),
    query: { items: { findFirst: () => Promise.resolve(current) } },
    update: () => ({
      set: (values: unknown) => ({
        where: () => {
          record.updates.push(values);
          return Promise.resolve();
        },
      }),
    }),
    insert: () => ({ values: () => Promise.resolve() }),
    delete: () => ({ where: () => Promise.resolve() }),
  };
  return {
    tx: tx as unknown as Parameters<typeof updateItemWithCardSync>[0],
    record,
  };
};

describe("updateItemWithCardSync with baseUpdatedAt", () => {
  it("refuses a notes change to an item written since, carrying the item", async () => {
    const { tx, record } = makeTx(false);
    const attempt = updateItemWithCardSync(
      tx,
      "user-1",
      "item-1",
      { notes: "mine" },
      { baseUpdatedAt: "2026-12-14T08:00:00Z" },
    );
    expect(attempt).rejects.toBeInstanceOf(ItemConflictError);
    const error = (await attempt.catch(
      (caught: unknown) => caught,
    )) as ItemConflictError;
    expect(error.item.id).toBe("item-1");
    expect(error.item.notes).toBe("theirs");
    expect(error.item.flashcardCount).toBe(0);
    expect(record.updates).toHaveLength(0);
  });

  it("writes when the base still matches", async () => {
    const { tx, record } = makeTx(true);
    await updateItemWithCardSync(
      tx,
      "user-1",
      "item-1",
      { notes: "mine" },
      { baseUpdatedAt: current.updatedAt },
    );
    expect(record.baseChecks).toBe(1);
    expect(record.updates).toHaveLength(1);
  });

  it("does not check when the patch leaves notes alone", async () => {
    const { tx, record } = makeTx(false);
    await updateItemWithCardSync(
      tx,
      "user-1",
      "item-1",
      { starred: true },
      { baseUpdatedAt: "2026-12-14T08:00:00Z" },
    );
    expect(record.baseChecks).toBe(0);
    expect(record.updates).toHaveLength(1);
  });

  it("does not check without a base (last write wins)", async () => {
    const { tx, record } = makeTx(false);
    await updateItemWithCardSync(tx, "user-1", "item-1", { notes: "mine" });
    expect(record.baseChecks).toBe(0);
    expect(record.updates).toHaveLength(1);
  });
});

describe("updatedAt", () => {
  const written = async (
    fields: Parameters<typeof updateItemWithCardSync>[3],
  ) => {
    const { tx, record } = makeTx(true);
    await updateItemWithCardSync(tx, "user-1", "item-1", fields);
    return record.updates[0];
  };

  it("stays when only a list's colour or place changes", async () => {
    expect(await written({ position: 2.5 })).toEqual({ position: 2.5 });
    expect(await written({ color: "teal", title: undefined })).toEqual({
      color: "teal",
    });
  });

  it("moves with any edit", async () => {
    expect(await written({ title: "New" })).toHaveProperty("updatedAt");
    expect(await written({ title: "New", color: "teal" })).toHaveProperty(
      "updatedAt",
    );
  });
});

describe("baseUpdatedAt validation", () => {
  const accepts = (value: string) =>
    updateItemFieldsSchema.safeParse({ baseUpdatedAt: value }).success;

  it("accepts ISO and Postgres forms with a zone", () => {
    expect(accepts("2026-12-14T09:00:00.654Z")).toBe(true);
    expect(accepts("2026-12-14 09:00:00.654321+00")).toBe(true);
    expect(accepts("2026-12-14T09:00:00+01:00")).toBe(true);
  });

  it("rejects anything else", () => {
    expect(accepts("2026-12-14T09:00:00")).toBe(false);
    expect(accepts("yesterday")).toBe(false);
    expect(accepts("2026-12-14T09:00:00Z'; drop table items")).toBe(false);
  });
});
