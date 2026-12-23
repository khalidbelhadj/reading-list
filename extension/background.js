import {
  isFresh,
  lookupItem,
  openItem,
  readCache,
  saveItem,
  updateItem,
  writeCache,
} from "./api.js";

const MENU_PAGE = "save-page";
const MENU_LINK = "save-link";
const SAVE_COMMAND = "save-current-page";

// Map a notification id -> { appUrl, itemId } to open when the user clicks it.
// Resolved to a web or app URL at click time per the user's "open in" setting.
const pendingOpens = new Map();

chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({
    id: MENU_PAGE,
    title: "Save page to reading list",
    contexts: ["page"],
  });
  chrome.contextMenus.create({
    id: MENU_LINK,
    title: "Save link to reading list",
    contexts: ["link"],
  });
});

const notify = (title, message, open) => {
  chrome.notifications.create(
    {
      type: "basic",
      iconUrl: chrome.runtime.getURL("icons/icon-128.png"),
      title,
      message,
      ...(open ? { buttons: [{ title: "Open" }] } : {}),
    },
    (id) => {
      if (open && id) pendingOpens.set(id, open);
    },
  );
};

const openFromNotification = (notificationId) => {
  const open = pendingOpens.get(notificationId);
  if (open) {
    void openItem(open.itemId);
    pendingOpens.delete(notificationId);
    chrome.notifications.clear(notificationId);
  }
};

chrome.notifications.onClicked.addListener(openFromNotification);
chrome.notifications.onButtonClicked.addListener(openFromNotification);

// --- saved-state badge -----------------------------------------------------
// A tick on the toolbar icon means "this page is already in your list", so the
// common question is answered without opening the popup at all.
const setBadge = (tabId, isSaved) => {
  if (tabId === undefined) return;
  // Both calls reject if the tab closed while a lookup was in flight, which is
  // routine — swallow it rather than litter the worker with rejections.
  chrome.action
    .setBadgeText({ tabId, text: isSaved ? "✓" : "" })
    .catch(() => {});
  if (isSaved) {
    chrome.action
      .setBadgeBackgroundColor({ tabId, color: "#1a73e8" })
      .catch(() => {});
  }
};

const isSavable = (url) => !!url && /^https?:/.test(url);

// Paint the badge from cache, then revalidate against the server and cache the
// answer so the popup can render instantly. Network failures leave whatever
// the cache said — a stale tick beats a spinner.
const refreshTabState = async (tabId, url) => {
  if (!isSavable(url)) {
    setBadge(tabId, false);
    return;
  }

  const cached = await readCache(url);
  if (cached) {
    setBadge(tabId, !!cached.item);
    // A recent answer is good enough; don't spend a request per tab switch.
    if (isFresh(cached)) return;
  }

  try {
    const { item } = await lookupItem(url);
    await writeCache(url, item);
    setBadge(tabId, !!item);
  } catch {
    // Signed out or offline; the popup surfaces the real error when opened.
  }
};

chrome.tabs.onActivated.addListener(async ({ tabId }) => {
  try {
    const tab = await chrome.tabs.get(tabId);
    void refreshTabState(tabId, tab.url);
  } catch {
    // Tab vanished between the event and the lookup.
  }
});

chrome.tabs.onUpdated.addListener((tabId, changeInfo, tab) => {
  // onUpdated fires for every loading tick; only a committed url change or a
  // finished load can alter the answer.
  if (changeInfo.url || changeInfo.status === "complete") {
    void refreshTabState(tabId, tab.url);
  }
});

// --- saving ----------------------------------------------------------------
// One path for every entry point (popup, context menu, keyboard shortcut), so
// the cache and badge stay correct however the item got saved.
const performSave = async (payload, { tabId, silent = false } = {}) => {
  if (!isSavable(payload.url)) {
    if (!silent) notify("Can't save that", "Only web pages can be saved.");
    return { ok: false };
  }

  try {
    const result = await saveItem(payload);
    // An item that was already there comes back without its read and favorite
    // state, so look it up.
    const item = result.ok
      ? {
          id: result.itemId,
          title: result.title,
          read: false,
          starred: false,
        }
      : ((await lookupItem(payload.url)).item ?? result.duplicate);
    await writeCache(payload.url, item);
    setBadge(tabId, true);

    if (!silent) {
      notify(
        result.ok ? "Saved to your reading list" : "Already in your list",
        item?.title || payload.title || payload.url,
        { appUrl: result.appUrl, itemId: item.id },
      );
    }
    return { ok: true, item };
  } catch (err) {
    // The popup may already have shown an optimistic tick, so a failure always
    // notifies — it's the only signal the user gets that the save didn't land.
    if (err?.code === "auth") {
      notify("Not signed in", "Sign in to your reading list, then try again.");
    } else if (err?.code === "network") {
      notify(
        "Couldn't reach your reading list",
        `Check the app URL in settings: ${err.appUrl}`,
      );
    } else {
      notify("Couldn't save", "Something went wrong. Try again.");
    }
    return { ok: false, code: err?.code };
  }
};

// The popup hands the write here and closes; the service worker outlives it,
// so the request completes either way.
chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.type !== "save") return undefined;
  performSave(message.payload, { tabId: message.tabId, silent: true }).then(
    sendResponse,
    () => sendResponse({ ok: false }),
  );
  return true; // keep the channel open for the async response
});

// Read and favorite, toggled in the popup. One at a time, so quick clicks reach
// the server in the order they were made.
let lastUpdate = Promise.resolve();

const performUpdate = async ({ url, itemId, fields }) => {
  try {
    await updateItem(itemId, fields);
    const cached = await readCache(url);
    if (cached?.item?.id === itemId) {
      await writeCache(url, { ...cached.item, ...fields });
    }
    return { ok: true };
  } catch {
    notify("Couldn't update that item", "Check your connection and try again.");
    return { ok: false };
  }
};

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.type !== "update") return undefined;
  lastUpdate = lastUpdate.then(() => performUpdate(message));
  lastUpdate.then(sendResponse);
  return true; // keep the channel open for the async response
});

chrome.contextMenus.onClicked.addListener(async (info, tab) => {
  const payload =
    info.menuItemId === MENU_LINK
      ? { url: info.linkUrl } // title fetched server-side
      : {
          url: info.pageUrl || tab?.url,
          title: tab?.title,
          faviconUrl: tab?.favIconUrl,
        };
  // A link save lands on some other page, so only badge the tab when we saved
  // the tab's own url.
  await performSave(payload, {
    tabId: info.menuItemId === MENU_LINK ? undefined : tab?.id,
  });
});

// --- reading aloud ---------------------------------------------------------
// --- saying formulas ---------------------------------------------------------
// The helper runs Claude Code on this Mac (helper/install.sh). Answers are kept,
// so hearing an article again asks nothing.
const MATH_HELPER = "com.readinglist.math";

const mathKey = async (model, paragraph) => {
  const bytes = new TextEncoder().encode(JSON.stringify(paragraph));
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes));
  const hash = [...digest].map((byte) => byte.toString(16).padStart(2, "0"));
  return `math:${model}:${hash.join("")}`;
};

const askMathHelper = async (request) => {
  try {
    const reply = await chrome.runtime.sendNativeMessage(MATH_HELPER, request);
    if (!reply?.error) return reply;
    console.warn("Couldn't say formulas:", reply.error);
    return { code: "failed" };
  } catch (error) {
    const isMissing = /not found|forbidden/i.test(error.message);
    return { code: isMissing ? "not-installed" : "failed" };
  }
};

const sayMath = async ({ model, paragraphs }) => {
  const keys = await Promise.all(
    paragraphs.map((paragraph) => mathKey(model, paragraph)),
  );
  const kept = await chrome.storage.local.get(keys);
  const missing = keys.flatMap((key, index) => (kept[key] ? [] : [index]));
  if (missing.length > 0) {
    const reply = await askMathHelper({
      model,
      paragraphs: missing.map((index) => paragraphs[index]),
    });
    if (reply.code) return reply;
    const fresh = {};
    missing.forEach((index, at) => {
      kept[keys[index]] = reply.words[at];
      // Ask again another time about any it skipped.
      if (!reply.words[at].includes(null)) fresh[keys[index]] = reply.words[at];
    });
    await chrome.storage.local.set(fresh);
  }
  return { words: keys.map((key) => kept[key]) };
};

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  const answers = {
    "say-math": () => sayMath(message),
    "check-math": () => askMathHelper({ isCheck: true }),
  };
  if (!Object.hasOwn(answers, message?.type)) return undefined;
  answers[message.type]().then(sendResponse, () => sendResponse({ code: "failed" }));
  return true; // keep the channel open for the async response
});

// The player in the page decides what to say. English goes to the natural voice,
// a model in an offscreen document (voice/). Other languages, and machines
// without a usable GPU, get the Mac's own voices, spoken from here. A page can't
// use its own speechSynthesis, because that needs a click on the page first and
// the click was in the popup.

// The model is far slower than speech without a GPU.
const hasGpu = async () => {
  try {
    return !!(await navigator.gpu?.requestAdapter());
  } catch {
    return false;
  }
};

// Two calls at once must not both create the document; Chrome allows one.
let opening = null;
const openNaturalVoice = async () => {
  if (!(await hasGpu())) return false;
  if (await chrome.offscreen.hasDocument()) return true;
  opening ??= chrome.offscreen
    .createDocument({
      url: "voice/voice.html",
      reasons: ["WORKERS"],
      justification: "Runs the speech model that reads pages aloud",
    })
    .finally(() => {
      opening = null;
    });
  await opening;
  return true;
};

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.type === "voice-idle") {
    chrome.offscreen.closeDocument().catch(() => {});
    return undefined;
  }
  if (message?.type !== "voice-open") return undefined;
  openNaturalVoice().then(sendResponse, () => sendResponse(false));
  return true; // keep the channel open for the async response
});

// --- the Mac's voices
//
// The port whose player holds the voice. Unset after the worker restarts.
let speakingPort = null;

const speakFor = (port, { id, text, from, rate, voice, lang }) => {
  const report = (event, charIndex = 0) => {
    try {
      port.postMessage({
        type: "speech",
        id,
        event,
        charIndex: from + charIndex,
      });
    } catch {
      // The page went away mid-sentence; onDisconnect stops the voice.
    }
  };
  speakingPort = port;
  chrome.tts
    .speak(text.slice(from), {
      rate,
      ...(voice ? { voiceName: voice } : { lang }),
      onEvent: (event) => report(event.type, event.charIndex),
    })
    .catch(() => report("error"));
};

const stopSpeakingFor = (port) => {
  // Another tab may have taken the voice since; leave that one talking.
  if (speakingPort && speakingPort !== port) return;
  speakingPort = null;
  chrome.tts.stop();
};

// The Mac's own voices load after the first request, which returns only the
// online ones. Wait for them, so the first listen doesn't go to a server.
const VOICE_ATTEMPTS = 15;
const VOICE_RETRY_MS = 200;
const loadVoices = async () => {
  let voices = [];
  for (let attempt = 0; attempt < VOICE_ATTEMPTS; attempt += 1) {
    voices = await chrome.tts.getVoices();
    if (voices.some((voice) => !voice.remote)) break;
    await new Promise((resolve) => setTimeout(resolve, VOICE_RETRY_MS));
  }
  return voices;
};

chrome.runtime.onConnect.addListener((port) => {
  if (port.name !== "mac-voice") return;
  port.onMessage.addListener((message) => {
    if (message.type === "speak") speakFor(port, message);
    if (message.type === "stop") stopSpeakingFor(port);
  });
  port.onDisconnect.addListener(() => stopSpeakingFor(port));
});

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.type !== "voices") return undefined;
  loadVoices().then(sendResponse, () => sendResponse([]));
  return true; // keep the channel open for the async response
});

// Save without opening the popup at all — the fastest path there is.
chrome.commands.onCommand.addListener(async (command) => {
  if (command !== SAVE_COMMAND) return;
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (!tab) return;
  await performSave(
    { url: tab.url, title: tab.title, faviconUrl: tab.favIconUrl },
    { tabId: tab.id },
  );
});
