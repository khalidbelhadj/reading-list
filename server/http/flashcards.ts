// Server-only implementations behind the HTTP API.
import { desc, eq } from "drizzle-orm";

import { flashcards, items } from "@/db/schema";
import { flashcardItemJoin, withCurrentUser } from "@/lib/db-helpers.server";
import { time } from "@/lib/perf";
import { safeAction } from "@/lib/safe-action";

export const getAllFlashcards = safeAction(async function getAllFlashcards() {
  return time("action:getAllFlashcards", async () => {
    return withCurrentUser(
      (tx, userId) =>
        tx
          .select({
            id: flashcards.id,
            front: flashcards.front,
            back: flashcards.back,
            state: flashcards.state,
            due: flashcards.due,
            interval: flashcards.interval,
            easeFactor: flashcards.easeFactor,
            reps: flashcards.reps,
            lapses: flashcards.lapses,
            itemId: flashcards.itemId,
            itemTitle: items.title,
            itemUrl: items.url,
            itemFaviconUrl: items.faviconUrl,
            createdAt: flashcards.createdAt,
            updatedAt: flashcards.updatedAt,
          })
          .from(flashcards)
          .leftJoin(items, flashcardItemJoin(userId))
          .where(eq(flashcards.userId, userId))
          .orderBy(desc(flashcards.createdAt)),
      "getAllFlashcards",
    );
  });
}, "Could not load flashcards. Please try again.");
