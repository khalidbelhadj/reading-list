import { describe, expect, test } from "bun:test";

import { leastUsedColor, LIST_COLORS, positionAt } from "@/lib/lists";

describe("leastUsedColor", () => {
  test("starts with the first preset and moves on as they are used", () => {
    expect(leastUsedColor([])).toBe(LIST_COLORS[0]);
    expect(leastUsedColor([LIST_COLORS[0]])).toBe(LIST_COLORS[1]);
  });

  test("comes round again once every preset is used", () => {
    expect(leastUsedColor([...LIST_COLORS])).toBe(LIST_COLORS[0]);
    expect(leastUsedColor([...LIST_COLORS, LIST_COLORS[0]])).toBe(
      LIST_COLORS[1],
    );
  });

  test("ignores colours it does not know", () => {
    expect(leastUsedColor([null, "chartreuse"])).toBe(LIST_COLORS[0]);
  });
});

describe("positionAt", () => {
  test("goes before, between and after the others", () => {
    expect(positionAt([1, 2, 3], 0)).toBeLessThan(1);
    const between = positionAt([1, 2, 3], 1);
    expect(between).toBeGreaterThan(1);
    expect(between).toBeLessThan(2);
    expect(positionAt([1, 2, 3], 3)).toBeGreaterThan(3);
  });

  test("clamps an index past the ends, and starts an empty order", () => {
    expect(positionAt([1, 2], 99)).toBeGreaterThan(2);
    expect(positionAt([1, 2], -5)).toBeLessThan(1);
    expect(positionAt([], 4)).toBe(1);
  });
});
