// Options page: shows the saved settings and saves every change at once.
// The background script listens for storage changes and redraws.
/* global messenger, DEFAULT_SETTINGS, normalizeSettings */

"use strict";

const form = document.getElementById("settings");
const resetButton = document.getElementById("reset");

function showSettings(settings) {
  for (const radio of form.elements.mode) {
    radio.checked = radio.value === settings.mode;
  }
  form.elements.showCount.checked = settings.showCount;
  // Colour inputs always report lower case; store whatever they give us
  // and let normalizeSettings tidy it.
  form.elements.idleColor.value = settings.idleColor.toLowerCase();
  form.elements.alertColor.value = settings.alertColor.toLowerCase();
}

function readForm() {
  return normalizeSettings({
    mode: form.elements.mode.value,
    showCount: form.elements.showCount.checked,
    idleColor: form.elements.idleColor.value,
    alertColor: form.elements.alertColor.value,
  });
}

async function loadSettings() {
  const stored = await messenger.storage.local.get(Object.keys(DEFAULT_SETTINGS));
  return normalizeSettings(stored);
}

async function save(settings) {
  await messenger.storage.local.set(settings);
}

form.addEventListener("input", () => {
  save(readForm()).catch((error) => console.error(`Could not save settings: ${error}`));
});

resetButton.addEventListener("click", () => {
  const defaults = { ...DEFAULT_SETTINGS };
  showSettings(defaults);
  save(defaults).catch((error) => console.error(`Could not save settings: ${error}`));
});

loadSettings()
  .then(showSettings)
  .catch((error) => console.error(`Could not load settings: ${error}`));
