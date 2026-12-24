import {
  getAppUrl,
  lookupItem,
  openItem,
  readCache,
  writeCache,
} from "./api.js";

const actionsEl = document.getElementById("actions");
const emptyEl = document.getElementById("empty");
const saveEl = document.getElementById("save");
const saveLabelEl = document.getElementById("save-label");
const readEl = document.getElementById("read");
const favoriteEl = document.getElementById("favorite");
const listenEl = document.getElementById("listen");
const listenLabelEl = document.getElementById("listen-label");

const JUST_SAVED_MS = 1300;

const context = {
  tab: null,
  item: null, // saved item, if any
};

const setButton = (button, label, state, text) => {
  button.dataset.state = state;
  // Screen readers announce every write, so only write real changes.
  if (label.textContent !== text) label.textContent = text;
};

// --- save ------------------------------------------------------------------
// The save button carries the page's whole saved state: what it says is both
// where things stand and what a click does next.
const SAVE_LABELS = {
  unsaved: "Save",
  "just-saved": "Saved",
  saved: "Open notes",
  "signed-out": "Sign in",
  error: "Retry save",
};

// --- read and favorite -----------------------------------------------------
const TOGGLES = [
  { button: readEl, field: "read", off: "Mark read", on: "Read" },
  { button: favoriteEl, field: "starred", off: "Favorite", on: "Favorited" },
];

// Shown once the page is saved. The state is missing when the server is older
// than this extension; hide the button then, rather than guess.
const renderToggles = () => {
  const isSaved = /^(just-saved|saved)$/.test(saveEl.dataset.state);
  for (const { button, field, off, on } of TOGGLES) {
    const value = context.item?.[field];
    button.hidden = !isSaved || value === undefined;
    button.setAttribute("aria-pressed", String(value === true));
    button.querySelector(".toggle-label").textContent = value ? on : off;
  }
};

let hasToggled = false;

// Optimistic, like saving: the worker does the write and outlives the popup.
const toggle = async (field) => {
  hasToggled = true;
  const value = !context.item[field];
  context.item = { ...context.item, [field]: value };
  renderToggles();
  // A page saved a moment ago has no id until the save comes back.
  if (pendingSave) await pendingSave;
  if (!context.item?.id) return;
  const { ok } = await chrome.runtime.sendMessage({
    type: "update",
    url: context.tab.url,
    itemId: context.item.id,
    fields: { [field]: value },
  });
  // Undo it, unless it has been clicked again since.
  if (!ok && context.item[field] === value) {
    context.item = { ...context.item, [field]: !value };
    renderToggles();
  }
};

let settleTimer;

const renderSave = (state) => {
  clearTimeout(settleTimer);
  setButton(saveEl, saveLabelEl, state, SAVE_LABELS[state]);
  renderToggles();
  // "Saved" is a moment; it settles into what you can do next.
  if (state === "just-saved") {
    settleTimer = setTimeout(() => renderSave("saved"), JUST_SAVED_MS);
  }
};

const showItem = (item) => {
  context.item = item;
  renderSave(item ? "saved" : "unsaved");
};

// In-flight optimistic save, if any. "Open notes" waits on it, because the
// item id only exists once the worker's write comes back.
let pendingSave = null;

const openNotes = async () => {
  if (pendingSave) await pendingSave;
  if (!context.item?.id) return;
  await openItem(context.item.id);
  window.close();
};

const signIn = async () => {
  await chrome.tabs.create({ url: await getAppUrl() });
  window.close();
};

// Optimistic: flip to the saved state on the click and hand the write to the
// service worker, which outlives this popup. A failure that arrives while the
// popup is still open is shown on the button; the worker also notifies.
const save = () => {
  context.item = { read: false, starred: false };
  renderSave("just-saved");
  pendingSave = chrome.runtime
    .sendMessage({
      type: "save",
      tabId: context.tab.id,
      payload: {
        url: context.tab.url,
        title: context.tab.title,
        faviconUrl: context.tab.favIconUrl,
      },
    })
    .then((result) => {
      if (result?.ok) {
        // Keep anything toggled while the save was on its way.
        context.item = hasToggled
          ? { ...result.item, ...context.item }
          : result.item;
        renderToggles();
        return;
      }
      pendingSave = null;
      context.item = null;
      renderSave(result?.code === "auth" ? "signed-out" : "error");
    })
    .catch(() => {
      // The worker notifies on failure; the popup is likely gone by now.
    });
};

const SAVE_ACTIONS = {
  unsaved: save,
  error: save,
  "just-saved": openNotes,
  saved: openNotes,
  "signed-out": signIn,
};

const initSave = async () => {
  const { url } = context.tab;
  // Show a usable button on the first frame from the worker's cache, then
  // correct it in place once the lookup returns.
  const cached = await readCache(url);
  if (!pendingSave) showItem(cached?.item ?? null);

  try {
    const { item } = await lookupItem(url);
    await writeCache(url, item);
    // Don't stomp an optimistic save that landed while this was in flight.
    if (!pendingSave && !hasToggled) showItem(item);
  } catch (error) {
    // Saving would fail anyway when signed out. Other failures leave Save in
    // place, and trying it reports what is wrong.
    if (!pendingSave && error?.code === "auth") renderSave("signed-out");
  }
};

// --- listen ----------------------------------------------------------------
const askPlayer = (type) =>
  chrome.tabs.sendMessage(context.tab.id, { type }, { frameId: 0 });

const renderListen = ({ isOpen, isPlaying }) => {
  if (!isOpen) setButton(listenEl, listenLabelEl, "idle", "Listen");
  else if (isPlaying) setButton(listenEl, listenLabelEl, "playing", "Pause");
  else setButton(listenEl, listenLabelEl, "paused", "Resume");
};

// Null when the player has never been loaded into this page.
const playerStatus = () => askPlayer("player-status").catch(() => null);

const loadPlayer = async () => {
  const target = { tabId: context.tab.id };
  await chrome.scripting.insertCSS({ target, files: ["player/page.css"] });
  await chrome.scripting.executeScript({
    target,
    files: [
      "player/math.js",
      "player/text.js",
      "player/explain.js",
      "player/voices.js",
      "player/view.js",
      "player/player.js",
    ],
  });
};

const listen = async () => {
  if (listenEl.dataset.state !== "idle") {
    renderListen(await askPlayer("player-toggle"));
    return;
  }
  try {
    if (!(await playerStatus())) await loadPlayer();
    const { ok } = await askPlayer("player-listen");
    if (ok) {
      window.close();
      return;
    }
  } catch {
    // Chrome keeps scripts out of some pages, such as its own web store.
  }
  listenEl.disabled = true;
  setButton(listenEl, listenLabelEl, "idle", "Can’t read");
  listenEl.title = "There’s no text to read on this page";
};

// --- start -----------------------------------------------------------------
const init = async () => {
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  context.tab = tab;

  if (!/^https?:/.test(tab?.url ?? "")) {
    actionsEl.hidden = true;
    emptyEl.hidden = false;
    return;
  }

  saveEl.addEventListener("click", () => SAVE_ACTIONS[saveEl.dataset.state]());
  for (const { button, field } of TOGGLES) {
    button.addEventListener("click", () => void toggle(field));
  }
  listenEl.addEventListener("click", listen);
  // Enter saves, unless a button has focus and will take it.
  document.addEventListener("keydown", (event) => {
    if (event.key === "Enter" && !event.target.closest("button")) {
      saveEl.click();
    }
  });

  void playerStatus().then((status) => status && renderListen(status));
  await initSave();
};

void init();
