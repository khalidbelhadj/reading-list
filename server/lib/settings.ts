import { z } from "zod";

// Stored values keep their historical names (`density: "cozy"` is what the
// UI calls "preview") so existing rows parse without migration; unknown or
// removed values fall back via `.catch`.
const groupBy = z.enum(["none", "day", "list"]).catch("day");
const sortBy = z
  .enum(["created-desc", "created-asc", "updated-desc", "updated-asc"])
  .catch("created-desc");

const settingsFields = {
  theme: z.enum(["system", "light", "dark"]).catch("system"),
  density: z.enum(["compact", "cozy"]).catch("cozy"),
  // How All items is shown; the sidebar has its own three.
  groupBy,
  sortBy,
  showRead: z.boolean().catch(false),
  sidebarGroupBy: groupBy,
  sidebarSortBy: sortBy,
  sidebarShowRead: z.boolean().catch(false),
  sounds: z.boolean().catch(true),
  // An item's sticky under its title in the lists.
  showStickies: z.boolean().catch(true),
};

// Loose: keys the apps don't know yet (or no longer use, such as Mental
// maths history) stay in the blob instead of being dropped on the next save.
export const settingsSchema = z.looseObject(settingsFields);

export type Settings = z.infer<typeof settingsSchema>;

export const DEFAULT_SETTINGS: Settings = {
  theme: "system",
  density: "cozy",
  groupBy: "day",
  sortBy: "created-desc",
  showRead: false,
  sidebarGroupBy: "day",
  sidebarSortBy: "created-desc",
  sidebarShowRead: false,
  sounds: true,
  showStickies: true,
};

// Let zod own the whole decision: every field already `.catch`es to its
// default, and the top-level `.catch` handles anything that isn't a usable
// object at all — null, an array (which is typeof "object", the exact hole a
// hand-rolled guard fell through), a legacy array-wrapped value, a string.
// Malformed input degrades to defaults instead of throwing and taking the
// whole action down.
const totalSettingsSchema = settingsSchema.catch(DEFAULT_SETTINGS);

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

// Some rows hold a legacy array: the old blob as a JSON string, then every
// later patch appended as an object (`data || patch` on an array appends).
// Fold them in order so the latest patch wins, instead of falling back to
// defaults and dropping every change made since.
const unwrapLegacy = (raw: unknown): unknown => {
  if (!Array.isArray(raw)) return raw;
  return raw.reduce<Record<string, unknown>>((merged, entry) => {
    if (isRecord(entry)) return { ...merged, ...entry };
    if (typeof entry !== "string") return merged;
    try {
      const parsed: unknown = JSON.parse(entry);
      return isRecord(parsed) ? { ...merged, ...parsed } : merged;
    } catch {
      return merged;
    }
  }, {});
};

export const parseSettings = (raw: unknown): Settings =>
  totalSettingsSchema.parse(unwrapLegacy(raw));

// A patch names only known keys.
export const settingsPatchSchema = z.object(settingsFields).partial();
export type SettingsPatch = z.infer<typeof settingsPatchSchema>;
