// Rating a card: one self-contained scheduling update on its row. Shared by
// the rateCard action (the apps) and the MCP rate_flashcard tool, so a card
// rated in chat moves exactly as one rated in review.
import { and, eq } from "drizzle-orm";

import { type db, type Tx } from "@/db";
import { flashcards } from "@/db/schema";
import { ActionError } from "@/lib/safe-action";
import {
  parseCardState,
  type Rating,
  schedule,
  type SrsState,
} from "@/lib/srs";

export const rateFlashcard = async (
  tx: Tx | typeof db,
  userId: string,
  args: {
    flashcardId: string;
    rating: Rating;
    // false for a cram run: stamps lastReviewedAt but never reschedules.
    affectsSchedule: boolean;
  },
): Promise<SrsState | null> => {
  const now = new Date().toISOString();
  const owned = and(
    eq(flashcards.id, args.flashcardId),
    eq(flashcards.userId, userId),
  );
  const [card] = await tx
    .select({
      state: flashcards.state,
      interval: flashcards.interval,
      easeFactor: flashcards.easeFactor,
      reps: flashcards.reps,
      lapses: flashcards.lapses,
      due: flashcards.due,
    })
    .from(flashcards)
    .where(owned);
  if (!card) throw new ActionError("Flashcard not found");

  if (!args.affectsSchedule) {
    // Cram: stamp lastReviewedAt only. updatedAt is deliberately untouched —
    // a cram pass isn't an edit and shouldn't reorder anything sorted by it.
    await tx.update(flashcards).set({ lastReviewedAt: now }).where(owned);
    return null;
  }

  const next = schedule(
    { ...card, state: parseCardState(card.state) },
    args.rating,
    now,
  );
  await tx
    .update(flashcards)
    .set({
      state: next.state,
      interval: next.interval,
      easeFactor: next.easeFactor,
      reps: next.reps,
      lapses: next.lapses,
      due: next.due,
      lastReviewedAt: now,
      updatedAt: now,
    })
    .where(owned);
  return next;
};
