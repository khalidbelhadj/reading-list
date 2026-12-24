// Shared helpers for talking to the reading-list server.
// Auth rides the Supabase cookie session from signing in on the server's
// /login page in this browser (credentials: include).

export const PRODUCTION_URL = "https://reading-list.khalidbelhadj.com";
const DEFAULT_DEV_URL = "http://localhost:3000";

const trim = (url) => url.replace(/\/+$/, "");

// Returns { devMode, appUrl } as stored (appUrl is the dev override).
export const getSettings = async () => {
  const { devMode = false, appUrl = DEFAULT_DEV_URL } =
    await chrome.storage.sync.get(["devMode", "appUrl"]);
  return { devMode, appUrl };
};

export const setSettings = async ({ devMode, appUrl }) => {
  await chrome.storage.sync.set({ devMode, appUrl: trim(appUrl) });
};

// The effective base url: the dev override when dev mode is on, else production.
export const getAppUrl = async () => {
  const { devMode, appUrl } = await getSettings();
  return trim(devMode && appUrl ? appUrl : PRODUCTION_URL);
};

// --- saved-state cache -----------------------------------------------------
// The popup used to block on a network lookup before it could render *any*
// button. It now renders from this cache immediately and revalidates in the
// background, so opening the popup is instant in the common case.
//
// Keys are a rough client-side normalization (drop the hash, lowercase the
// host) — enough to hit for the same page revisited, while the server stays
// the authority on what counts as a duplicate. chrome.storage.session clears
// on browser restart, which is the right lifetime for a cache we can rebuild.
export const cacheKey = (url) => {
  try {
    const parsed = new URL(url);
    parsed.hash = "";
    parsed.hostname = parsed.hostname.toLowerCase();
    return `item:${parsed.toString()}`;
  } catch {
    return `item:${url}`;
  }
};

// How long a cached lookup is trusted without re-asking the server. Bounds the
// request rate when someone cycles through tabs, which fires a lookup per
// activation otherwise.
export const CACHE_TTL_MS = 5 * 60 * 1000;

// Cached lookup result: { item, fetchedAt } where item is the saved row or
// null. Returns undefined when we've never looked this url up.
export const readCache = async (url) => {
  const key = cacheKey(url);
  const stored = await chrome.storage.session.get(key);
  return stored[key];
};

export const isFresh = (cached) =>
  !!cached && Date.now() - (cached.fetchedAt ?? 0) < CACHE_TTL_MS;

export const writeCache = async (url, item) => {
  await chrome.storage.session.set({
    [cacheKey(url)]: { item, fetchedAt: Date.now() },
  });
};

// Deep link the Mac and iPhone apps resolve to a specific item.
export const itemDeepLink = (itemId) =>
  `readinglist-app://item/${encodeURIComponent(itemId)}`;

// Open a saved item in the app (the browser hands the url to it).
export const openItem = async (itemId) => {
  await chrome.tabs.create({ url: itemDeepLink(itemId) });
};

// Look up whether the given url is already saved. Returns { item, appUrl }
// where item is { id, title, url, faviconUrl, read, starred } or null.
// Throws { code } on auth/network/server failures, like saveItem.
export const lookupItem = async (url) => {
  const appUrl = await getAppUrl();
  let res;
  try {
    res = await fetch(
      `${appUrl}/api/extension/items?url=${encodeURIComponent(url)}`,
      { credentials: "include" },
    );
  } catch {
    throw { code: "network", appUrl };
  }
  if (res.status === 401) throw { code: "auth", appUrl };
  if (!res.ok) throw { code: "server", appUrl, status: res.status };
  const data = await res.json();
  return { item: data.item ?? null, appUrl };
};

// Change a saved item's fields ({ read } or { starred }), through the same route
// the apps use. Throws { code } on failure, like saveItem.
export const updateItem = async (itemId, fields) => {
  const appUrl = await getAppUrl();
  let res;
  try {
    res = await fetch(`${appUrl}/api/items/${encodeURIComponent(itemId)}`, {
      method: "PATCH",
      credentials: "include",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(fields),
    });
  } catch {
    throw { code: "network", appUrl };
  }
  if (res.status === 401) throw { code: "auth", appUrl };
  if (!res.ok) throw { code: "server", appUrl, status: res.status };
};

// POST to the app's extension endpoint. Returns the parsed CreateItemResult
// ({ ok: true, itemId } | { ok: false, duplicate }) plus an `appUrl` for links.
// Throws { code: "auth" } on 401 so callers can prompt the user to sign in.
export const saveItem = async ({
  url,
  title,
  faviconUrl,
  allowDuplicateUrl,
}) => {
  const appUrl = await getAppUrl();
  let res;
  try {
    res = await fetch(`${appUrl}/api/extension/items`, {
      method: "POST",
      credentials: "include",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ url, title, faviconUrl, allowDuplicateUrl }),
    });
  } catch {
    throw { code: "network", appUrl };
  }
  if (res.status === 401) throw { code: "auth", appUrl };
  if (!res.ok) throw { code: "server", appUrl, status: res.status };
  const data = await res.json();
  return { ...data, appUrl };
};
