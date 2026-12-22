import type { items } from "@/db/schema";

// An item as the API returns it: the row plus its card count.
export type Item = typeof items.$inferSelect & {
  flashcardCount: number;
};
