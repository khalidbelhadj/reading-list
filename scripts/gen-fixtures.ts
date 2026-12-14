// Fixtures for the Swift ports of TypeScript logic. Each helper that was
// ported rather than shared (the scheduler, the review order, date groups,
// relative time, YouTube ids, item order, the card format) is run here over a
// fixed set of inputs; `swift test` replays the same inputs through the Swift
// version and compares. A port that drifts fails the check.
//
//   bun run gen:fixtures          write the JSON files below
//   bun run gen:fixtures --check  fail when they are stale
//
// Two targets: mac/ (the app being replaced) and apple/ (the native rebuild,
// which owns the card format fixtures). mac/'s `card-notes.json` is no longer
// written: its Swift port rewrites the pre-December 2026 `<card>` shape, which
// lib/card-parse.ts no longer writes, so that file stays frozen as it was.
//
// Runs under TZ=UTC (package.json), since date grouping uses local time.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

import { interleaveByItem } from "@/components/shell/review-order";
import { groupByDate } from "@/lib/date-groups";
import { timeAgo } from "@/lib/format-time";
import { compareItems } from "@/lib/item-sort";
import { type Rating, schedule, type SrsState } from "@/lib/srs";
import { type Item } from "@/lib/types";
import { getYouTubeVideoId } from "@/lib/url";

import { cardFormatFixtures } from "./card-fixtures";
import { repoRoot } from "./profiles";

const MAC = join(repoRoot, "mac", "Tests", "ReadingListTests", "Fixtures");
const APPLE = join(repoRoot, "apple", "Tests", "ReadingCoreTests", "Fixtures");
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

// --- date groups ---
const dates = [
  "2026-09-13T08:00:00.000Z",
  "2026-09-12T23:30:00.000Z",
  "2026-09-11T12:00:00.000Z",
  "2026-09-07T12:00:00.000Z",
  "2026-09-06T12:00:00.000Z",
  "2026-09-01T00:00:00.000Z",
  "2026-08-31T23:59:00.000Z",
  "2026-07-15T12:00:00.000Z",
  "2025-12-31T12:00:00.000Z",
];
fixtures["date-groups"] = {
  now: NOW,
  groups: groupByDate(dates, (date) => date, new Date(NOW)).map(
    ({ group, entries }) => ({
      key: group.key,
      label: group.label,
      entries,
    }),
  ),
};

// --- relative time ---
const ages = [
  0,
  30_000,
  60_000,
  59 * 60_000,
  60 * 60_000,
  23 * 3_600_000,
  24 * 3_600_000,
  6 * 86_400_000,
  29 * 86_400_000,
  30 * 86_400_000,
  364 * 86_400_000,
  365 * 86_400_000,
  800 * 86_400_000,
];
fixtures["time-ago"] = ages.map((ms) => {
  const iso = new Date(new Date(NOW).getTime() - ms).toISOString();
  return { iso, now: NOW, label: timeAgo(iso, NOW) };
});

// --- YouTube ids ---
const urls = [
  "https://www.youtube.com/watch?v=x1npPrzyKfs",
  "https://youtube.com/watch?v=x1npPrzyKfs&t=42s",
  "https://m.youtube.com/watch?v=x1npPrzyKfs",
  "https://youtu.be/x1npPrzyKfs",
  "https://youtu.be/x1npPrzyKfs/",
  "https://www.youtube.com/shorts/x1npPrzyKfs",
  "https://www.youtube.com/embed/x1npPrzyKfs/",
  "https://www.youtube.com/live/x1npPrzyKfs",
  "https://www.youtube.com/watch?v=short",
  "https://example.com/watch?v=x1npPrzyKfs",
  "not a url",
  "",
];
fixtures["youtube"] = urls.map((url) => ({ url, id: getYouTubeVideoId(url) }));

// --- item order ---
const item = (
  id: string,
  title: string,
  createdAt: string,
  updatedAt = createdAt,
): Item => ({
  id,
  userId: "u",
  title,
  url: "",
  faviconUrl: null,
  starred: false,
  notes: null,
  read: false,
  readAt: null,
  hiddenFromReview: false,
  createdAt,
  updatedAt,
  flashcardCount: 0,
});
const items = [
  item("3", "beta", "2026-09-01T00:00:00.000Z", "2026-09-05T00:00:00.000Z"),
  item("1", "Alpha", "2026-09-01T00:00:00.000Z", "2026-09-02T00:00:00.000Z"),
  item("2", "alpha", "2026-09-01T00:00:00.000Z", "2026-09-03T00:00:00.000Z"),
  item("4", "Gamma", "2026-09-03T00:00:00.000Z"),
  item("5", "delta", "2026-08-30T00:00:00.000Z", "2026-09-10T00:00:00.000Z"),
];
fixtures["item-sort"] = {
  items,
  createdDesc: [...items]
    .sort((a, b) => compareItems(a, b))
    .map((entry) => entry.id),
  createdAsc: [...items]
    .sort((a, b) => compareItems(a, b, "createdAt", 1))
    .map((entry) => entry.id),
  updatedDesc: [...items]
    .sort((a, b) => compareItems(a, b, "updatedAt"))
    .map((entry) => entry.id),
};

// Where each fixture is written; everything not listed goes to mac/ only.
const targets: Record<string, string[]> = { "card-format": [APPLE] };
fixtures["card-format"] = cardFormatFixtures();

const check = process.argv.includes("--check");
let stale = false;
for (const [name, value] of Object.entries(fixtures)) {
  const text = `${JSON.stringify(value, null, 2)}\n`;
  for (const directory of targets[name] ?? [MAC]) {
    const file = join(directory, `${name}.json`);
    const current = existsSync(file) ? readFileSync(file, "utf8") : null;
    if (current === text) continue;
    if (check) {
      stale = true;
      console.error(`${file} is stale; run \`bun run gen:fixtures\``);
      continue;
    }
    mkdirSync(directory, { recursive: true });
    writeFileSync(file, text);
    console.log(`wrote ${file}`);
  }
}
if (stale) process.exit(1);
