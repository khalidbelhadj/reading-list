// What a list has that an item doesn't: a colour from a preset and a place in
// the order. Pure helpers, shared by the API and the MCP tools.

/**
 * The preset colours, by name; the apps choose the shades
 * (apple/Sources/ReadingCore/Models/ListColor.swift holds the same names).
 */
export const LIST_COLORS = [
  "blue",
  "orange",
  "green",
  "violet",
  "red",
  "teal",
  "pink",
  "amber",
  "indigo",
  "gray",
] as const;
export type ListColor = (typeof LIST_COLORS)[number];

/** The preset used least by the lists there are, the earliest on a tie. */
export const leastUsedColor = (used: (string | null)[]): ListColor => {
  const count = (color: ListColor) =>
    used.filter((other) => other === color).length;
  return LIST_COLORS.reduce((best, color) =>
    count(color) < count(best) ? color : best,
  );
};

/**
 * The position that puts a list at `index` among `others` (the other lists'
 * positions, in order): between its neighbours, so a move writes one row.
 */
export const positionAt = (others: number[], index: number): number => {
  const place = Math.max(0, Math.min(index, others.length));
  const before = others[place - 1];
  const after = others[place];
  if (before === undefined) return after === undefined ? 1 : after - 1;
  return after === undefined ? before + 1 : (before + after) / 2;
};
