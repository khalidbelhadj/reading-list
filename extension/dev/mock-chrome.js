// DEV ONLY. A tiny stand-in for the chrome.* APIs so popup.html and
// options.html can be rendered in a plain browser tab. Not part of the
// extension: it is not in manifest.json and build.sh leaves dev/ out of the zip.
//
// ?state=unsaved | saved | signedout | error | unsavable | long | nofavicon
// &click=1  clicks the primary action after load (shows the just-saved state)
// &openin=app  starts the options page on "Mac app"
(() => {
  const params = new URLSearchParams(location.search);
  const state = params.get("state") || "unsaved";
  const store = {};
  if (params.get("openin")) store.openIn = params.get("openin");
  if (params.get("dev")) {
    store.devMode = true;
    store.appUrl = "http://localhost:3000";
  }

  const favicon =
    state === "nofavicon"
      ? undefined
      : "data:image/svg+xml," +
        encodeURIComponent(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><rect width="32" height="32" rx="7" fill="#e5484d"/><text x="16" y="22" font-size="18" text-anchor="middle" fill="#fff" font-family="sans-serif">N</text></svg>',
        );
  const title =
    state === "long"
      ? "How to build a calm, minimal browser extension that feels like it belongs next to the native apps you already use every day"
      : "The unreasonable effectiveness of quiet interfaces";
  const tab = {
    id: 1,
    title,
    url:
      state === "unsavable"
        ? "chrome://extensions"
        : "https://www.example-essays.com/quiet-interfaces",
    favIconUrl: favicon,
  };

  const get = async (keys) => {
    const out = {};
    for (const key of [].concat(keys ?? Object.keys(store))) {
      if (key in store) out[key] = store[key];
    }
    return out;
  };

  window.chrome = {
    storage: {
      sync: { get, set: async (values) => Object.assign(store, values) },
      session: { get: async () => ({}), set: async () => {} },
    },
    tabs: {
      query: async () => [tab],
      create: async ({ url }) => console.log("tabs.create", url),
    },
    runtime: {
      openOptionsPage: () => console.log("openOptionsPage"),
      sendMessage: async () => ({ ok: true, item: { id: "abc", title } }),
    },
  };

  window.fetch = async () => {
    if (state === "signedout") return new Response("{}", { status: 401 });
    if (state === "error") throw new TypeError("network");
    const item =
      state === "saved" || state === "long"
        ? { id: "abc", title, faviconUrl: favicon }
        : null;
    return new Response(JSON.stringify({ item }), { status: 200 });
  };

  // Screenshots run on virtual time, which freezes transitions mid-way.
  const style = document.createElement("style");
  style.textContent = "*{transition:none!important;animation:none!important}";
  document.head.append(style);

  if (params.get("click")) {
    window.addEventListener("load", () =>
      setTimeout(() => document.getElementById("action")?.click(), 150),
    );
  }
})();
