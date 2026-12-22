// Fixtures for logic that exists twice, in TypeScript on the server and in
// Swift in the apps, and must agree: the scheduler (the server's rateCard and
// the apps' offline ratings), the review order (MCP's get_review_queue and
// the apps' queue) and the card format (both parse cards out of the notes).
// Each is run here over a fixed set of inputs; `swift test` replays the same
// inputs through the Swift version and compares. A port that drifts fails.
//
//   bun run gen:fixtures          write the JSON files below
//   bun run gen:fixtures --check  fail when they are stale
//
// date-groups.json and item-sort.json in the same folder are frozen: those
// helpers live only in Swift now.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

import { interleaveByItem } from "@/lib/review-order";
import { type Rating, schedule, type SrsState } from "@/lib/srs";

import { cardFormatFixtures } from "./card-fixtures";
import { serverRoot } from "./profiles";

const APPLE = join(
  serverRoot,
  "..",
  "apple",
  "Tests",
  "ReadingCoreTests",
  "Fixtures",
);
const NOW = "2026-09-13T10:00:00.000Z";

const fixtures: Record<string, unknown> = {};

// --- the scheduler ---
const states: SrsState[] = [
  { state: "new", interval: 0, easeFactor: 2.5, reps: 0, lapses: 0, due: NOW },
  {
    state: "learning",
    interval: 0,
    easeFactor: 2.5,
    reps: 0,
    lapses: 0,
    due: NOW,
  },
  {
    state: "relearning",
    interval: 6,
    easeFactor: 2.1,
    reps: 4,
    lapses: 1,
    due: NOW,
  },
  {
    state: "review",
    interval: 6,
    easeFactor: 2.5,
    reps: 3,
    lapses: 0,
    due: NOW,
  },
  {
    state: "review",
    interval: 1,
    easeFactor: 1.3,
    reps: 1,
    lapses: 2,
    due: NOW,
  },
  {
    state: "review",
    interval: 21,
    easeFactor: 2.8,
    reps: 7,
    lapses: 0,
    due: NOW,
  },
];
const ratings: Rating[] = ["again", "hard", "good", "easy"];
fixtures["srs"] = states.flatMap((prev) =>
  ratings.map((rating) => ({
    prev,
    rating,
    next: schedule(prev, rating, NOW),
  })),
);

// --- the review order ---
const cards = [
  { id: "a1", itemId: "a", due: "2026-09-01T00:00:00.000Z" },
  { id: "a2", itemId: "a", due: "2026-09-02T00:00:00.000Z" },
  { id: "a3", itemId: "a", due: "2026-09-03T00:00:00.000Z" },
  { id: "b1", itemId: "b", due: "2026-09-04T00:00:00.000Z" },
  { id: "o", itemId: null, due: "2026-09-05T00:00:00.000Z" },
  { id: "c1", itemId: "c", due: "2026-08-30T00:00:00.000Z" },
  { id: "b2", itemId: "b", due: "2026-09-06T00:00:00.000Z" },
];
fixtures["review-order"] = {
  cards,
  order: interleaveByItem(cards).map((card) => card.id),
};

fixtures["card-format"] = cardFormatFixtures();

const check = process.argv.includes("--check");
let stale = false;
for (const [name, value] of Object.entries(fixtures)) {
  const text = `${JSON.stringify(value, null, 2)}\n`;
  {
    const file = join(APPLE, `${name}.json`);
    const current = existsSync(file) ? readFileSync(file, "utf8") : null;
    if (current === text) continue;
    if (check) {
      stale = true;
      console.error(`${file} is stale; run \`bun run gen:fixtures\``);
      continue;
    }
    mkdirSync(APPLE, { recursive: true });
    writeFileSync(file, text);
    console.log(`wrote ${file}`);
  }
}
if (stale) process.exit(1);
