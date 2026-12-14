import { describe, expect, test } from "bun:test";

import { DEFAULT_SETTINGS, parseSettings } from "@/lib/settings";

describe("parseSettings", () => {
  test("reads a plain object", () => {
    expect(parseSettings({ showRead: true }).showRead).toBe(true);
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
