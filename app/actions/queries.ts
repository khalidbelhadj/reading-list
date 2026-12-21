// Server-only implementations behind the HTTP API.
import { asc, desc, eq, sql } from "drizzle-orm";

import { flashcards, items } from "@/db/schema";
import { withCurrentUser } from "@/lib/db-helpers.server";
import { time } from "@/lib/perf";
import { safeAction } from "@/lib/safe-action";
import type { Item } from "@/lib/types";

export const fetchItems = safeAction(async function fetchItems(): Promise<
  Item[]
> {
  return time("action:fetchItems", async () => {
    const [allItems, counts] = await withCurrentUser((tx, userId) => {
      return Promise.all([
        tx.query.items.findMany({
          where: eq(items.userId, userId),
          // Ties on createdAt (e.g. items created in one MCP batch) need a
          // total order or they swap between refetches.
          orderBy: [desc(items.createdAt), asc(items.title), asc(items.id)],
        }),
        tx
          .select({
            itemId: flashcards.itemId,
            count: sql<number>`count(*)::int`,
          })
          .from(flashcards)
          .where(eq(flashcards.userId, userId))
          .groupBy(flashcards.itemId),
      ]);
    }, "fetchItems");

    const countById = new Map(
      counts.filter((r) => r.itemId !== null).map((r) => [r.itemId!, r.count]),
    );

    return allItems.map((item) => ({
      ...item,
      flashcardCount: countById.get(item.id) ?? 0,
    })) as Item[];
  });
}, "Could not load items. Please try again.");
