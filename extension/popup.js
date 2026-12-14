import {
  getAppUrl,
  lookupItem,
  openItem,
  readCache,
  writeCache,
} from "./api.js";

const card = document.getElementById("card");
const faviconEl = document.getElementById("favicon");
const faviconFallbackEl = document.getElementById("favicon-fallback");
const titleEl = document.getElementById("title");
const hostEl = document.getElementById("host");
const statusTextEl = document.getElementById("status-text");
const actionEl = document.getElementById("action");
const settingsEl = document.getElementById("settings");

const ctx = {
  tab: null,
  appUrl: "http://localhost:3000",
  item: null, // saved item, if any
};

// One place decides what the card shows: a state name (drives colour), the
// status line, and the single primary action (or none).
const render = (state, statusText, action) => {
  card.dataset.state = state;
  statusTextEl.textContent = statusText;
  actionEl.hidden = !action;
  if (action) {
    actionEl.textContent = action.label;
    actionEl.onclick = action.onclick;
  }
};

const setFavicon = (url) => {
  const usable = url && /^https?:|^data:/.test(url);
  faviconEl.hidden = !usable;
  faviconFallbackEl.style.display = usable ? "none" : "";
  if (!usable) return;
  faviconEl.src = url;
  faviconEl.onerror = () => {
    faviconEl.hidden = true;
    faviconFallbackEl.style.display = "";
  };
};

const hostOf = (url) => {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return url;
  }
};

// In-flight optimistic save, if any. "Open notes" waits on it, because the
// item id only exists once the worker's write comes back.
let pendingSave = null;

const openCurrentItem = async () => {
  if (pendingSave) await pendingSave;
  if (!ctx.item) return;
  await openItem(ctx.appUrl, ctx.item.id);
  window.close();
};

const openSignIn = async () => {
  await chrome.tabs.create({ url: ctx.appUrl });
  window.close();
};

const openSettings = () => chrome.runtime.openOptionsPage();

// --- states ---
const renderSaved = ({ justSaved = false } = {}) =>
  render(
    justSaved ? "just-saved" : "saved",
    justSaved ? "Saved" : "Already in your list",
    { label: "Open notes", onclick: openCurrentItem },
  );

const renderSignedOut = () =>
  render("signed-out", "Not signed in", {
    label: "Sign in",
    onclick: openSignIn,
  });

const renderUnreachable = () =>
  render("error", "Couldn’t reach your reading list", {
    label: "Open settings",
    onclick: openSettings,
  });

const renderUnsavable = () =>
  render("unsavable", "This page can’t be saved", null);

const renderFailure = (err) =>
  err?.code === "auth" ? renderSignedOut() : renderUnreachable();

// Optimistic: flip to the saved state on the click and hand the write to the
// service worker, which outlives this popup. A failure that arrives while the
// popup is still open is shown in place; otherwise the worker notifies.
const doSave = () => {
  ctx.item = null;
  pendingSave = chrome.runtime
    .sendMessage({
      type: "save",
      tabId: ctx.tab.id,
      payload: {
        url: ctx.tab.url,
        title: ctx.tab.title,
        faviconUrl: ctx.tab.favIconUrl,
      },
    })
    .then((result) => {
      if (result?.ok) {
        ctx.item = result.item;
      } else {
        pendingSave = null;
        render("error", "Couldn’t save this page", {
          label: "Try again",
          onclick: doSave,
        });
      }
    })
    .catch(() => {
      // The worker notifies on failure; the popup is likely gone by now.
    });
  renderSaved({ justSaved: true });
};

const renderUnsaved = () =>
  render("unsaved", "Not in your list yet", {
    label: "Save to reading list",
    onclick: doSave,
  });

const showItem = (item, tab) => {
  ctx.item = item;
  if (item) {
    if (item.title) titleEl.textContent = item.title;
    setFavicon(item.faviconUrl || tab.favIconUrl);
    renderSaved();
  } else {
    renderUnsaved();
  }
};

const init = async () => {
  const [[tab], appUrl] = await Promise.all([
    chrome.tabs.query({ active: true, currentWindow: true }),
    getAppUrl(),
  ]);
  ctx.tab = tab;
  ctx.appUrl = appUrl;

  const savable = tab && /^https?:/.test(tab.url || "");
  if (!savable) {
    titleEl.textContent = tab?.title || "No page";
    hostEl.textContent = tab?.url ? hostOf(tab.url) : "";
    setFavicon(tab?.favIconUrl);
    renderUnsavable();
    return;
  }

  // Identity from the tab itself: always available, never waits.
  titleEl.textContent = tab.title || hostOf(tab.url);
  hostEl.textContent = hostOf(tab.url);
  setFavicon(tab.favIconUrl);

  // Show a usable card on the first frame from the worker's cache, then
  // correct it in place once the lookup returns.
  const cached = await readCache(tab.url);
  showItem(cached?.item ?? null, tab);

  try {
    const { item, appUrl: resolvedUrl } = await lookupItem(tab.url);
    ctx.appUrl = resolvedUrl;
    await writeCache(tab.url, item);
    // Don't stomp an optimistic save that landed while this was in flight.
    if (!pendingSave) showItem(item, tab);
  } catch (err) {
    // Signed out always wins, since saving would fail anyway. Other failures
    // only matter when there was nothing cached to show.
    if (!pendingSave && (err?.code === "auth" || !cached)) renderFailure(err);
  }
};

// Enter triggers the primary action.
document.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !actionEl.hidden && e.target !== actionEl) {
    actionEl.click();
  }
});

settingsEl.addEventListener("click", openSettings);

init();
