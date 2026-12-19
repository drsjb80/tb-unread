// The add-on's settings: defaults and validation. Shared by the
// background script and the options page, and tested with Jest.

"use strict";

const COUNT_MODES = ["new", "unread"];
const HEX_COLOR = /^#[0-9A-Fa-f]{6}$/;

const DEFAULT_SETTINGS = Object.freeze({
  // "new": arrived since you last looked at the inbox. "unread": not yet read.
  mode: "new",
  // Show the number next to the icon (only when it is above zero).
  showCount: false,
  // macOS's standard green and blue.
  idleColor: "#34C759", // nothing to look at
  alertColor: "#007AFF", // something to look at
});

function isHexColor(value) {
  return typeof value === "string" && HEX_COLOR.test(value);
}

// Turn whatever is in storage (possibly missing, old or tampered with)
// into a complete, valid settings object.
function normalizeSettings(raw) {
  const source = raw !== null && typeof raw === "object" ? raw : {};
  return {
    mode: COUNT_MODES.includes(source.mode) ? source.mode : DEFAULT_SETTINGS.mode,
    showCount:
      typeof source.showCount === "boolean" ? source.showCount : DEFAULT_SETTINGS.showCount,
    idleColor: isHexColor(source.idleColor)
      ? source.idleColor.toUpperCase()
      : DEFAULT_SETTINGS.idleColor,
    alertColor: isHexColor(source.alertColor)
      ? source.alertColor.toUpperCase()
      : DEFAULT_SETTINGS.alertColor,
  };
}

if (typeof module !== "undefined") {
  module.exports = { COUNT_MODES, DEFAULT_SETTINGS, isHexColor, normalizeSettings };
}
