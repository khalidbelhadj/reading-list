// Server-only implementation — see ./index.ts for the RPC layer.
//
// Reviews are ephemeral: the client derives its queue from the flashcards
// cache and rating a card is a single, self-contained scheduling update on
// the card's row (lib/review.server.ts). There is no session record and no
// event log.
import { withCurrentUser } from "@/lib/db-helpers.server";
import { rateFlashcard } from "@/lib/review.server";
import { safeAction } from "@/lib/safe-action";
import { parseInput, rateCardSchema } from "@/lib/schemas";
import { type Rating } from "@/lib/srs";

export const rateCard = safeAction(async function rateCard(args: {
  flashcardId: string;
  rating: Rating;
  // false for a cram run: stamps lastReviewedAt but never reschedules.
  affectsSchedule: boolean;
}): Promise<void> {
  parseInput(rateCardSchema, args);
  await withCurrentUser(async (tx, userId) => {
    await rateFlashcard(tx, userId, args);
  }, "rateCard");
}, "Could not rate card. Please try again.");
