import { describe, expect, test } from "bun:test";

import {
  DEFAULT_SETTINGS,
  parseSettings,
  settingsPatchSchema,
} from "@/lib/settings";

describe("parseSettings", () => {
  test("reads a plain object", () => {
    expect(parseSettings({ showRead: true }).showRead).toBe(true);
  });

  test("keeps keys the apps don't know", () => {
    const settings = parseSettings({ showRead: true, mathsRuns: [1, 2] });
    expect(settings.mathsRuns).toEqual([1, 2]);
  });

  test("the sidebar's list options are its own", () => {
    const settings = parseSettings({ groupBy: "list", showRead: true });
    expect(settings.sidebarGroupBy).toBe("day");
    expect(settings.sidebarShowRead).toBe(false);
    expect(settingsPatchSchema.parse({ sidebarGroupBy: "list" })).toEqual({
      sidebarGroupBy: "list",
    });
  });

  test("stickies show in the lists until turned off", () => {
    expect(parseSettings({}).showStickies).toBe(true);
    expect(settingsPatchSchema.parse({ showStickies: false })).toEqual({
      showStickies: false,
    });
  });

  test("falls back to defaults for junk", () => {
    expect(parseSettings(null)).toEqual(DEFAULT_SETTINGS);
    expect(parseSettings("nope")).toEqual(DEFAULT_SETTINGS);
  });

  test("folds the legacy array: the old blob, then each later patch", () => {
    const legacy = [
      JSON.stringify({ theme: "dark", showRead: false, sounds: true }),
      { showRead: true },
      { sounds: false },
      42,
    ];
    const settings = parseSettings(legacy);
    expect(settings.theme).toBe("dark");
    expect(settings.showRead).toBe(true);
    expect(settings.sounds).toBe(false);
  });
});
