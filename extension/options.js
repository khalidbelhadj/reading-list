import { getSettings, setSettings } from "./api.js";

const toggle = document.getElementById("dev-toggle");
const urlField = document.getElementById("url-field");
const input = document.getElementById("app-url");
const savedMsg = document.getElementById("saved-msg");

let hideTimer;

const isOn = (el) => el.getAttribute("aria-checked") === "true";

const current = () => ({
  devMode: isOn(toggle),
  appUrl: input.value.trim(),
});

// Changes save as you make them; a quiet "Saved" confirms it.
const persist = async () => {
  urlField.hidden = !isOn(toggle);
  await setSettings(current());
  savedMsg.classList.add("visible");
  clearTimeout(hideTimer);
  hideTimer = setTimeout(() => savedMsg.classList.remove("visible"), 1500);
};

const init = async () => {
  const settings = await getSettings();
  input.value = settings.appUrl;
  toggle.setAttribute("aria-checked", String(settings.devMode));
  urlField.hidden = !settings.devMode;
  if (settings.devMode) document.getElementById("advanced").open = true;
};

toggle.addEventListener("click", () => {
  toggle.setAttribute("aria-checked", String(!isOn(toggle)));
  void persist();
});

input.addEventListener("change", () => void persist());

init();
