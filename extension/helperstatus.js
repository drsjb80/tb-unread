// Whether the menu-bar helper is running, so the options page can say so
// instead of leaving people to dig through the Error Console. Shared by the
// background script and the options page, and tested with Jest.

"use strict";

const HELPER_STATES = Object.freeze({
  CONNECTED: "connected", // started, and has not disconnected
  MISSING: "missing", // Thunderbird could not find the registration file
  STOPPED: "stopped", // it ran, then quit or crashed
});

// Thunderbird's wording when the registration file is missing or does not
// allow this add-on. Both mean "install or set up the helper".
const MISSING_HOST_TEXT = "No such native application";

// errorMessage: the port's error message, or nothing if the helper simply quit.
function stateAfterDisconnect(errorMessage) {
  if (typeof errorMessage === "string" && errorMessage.includes(MISSING_HOST_TEXT)) {
    return HELPER_STATES.MISSING;
  }
  return HELPER_STATES.STOPPED;
}

function isHelperState(value) {
  return Object.values(HELPER_STATES).includes(value);
}

if (typeof module !== "undefined") {
  module.exports = { HELPER_STATES, stateAfterDisconnect, isHelperState };
}
