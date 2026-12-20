const { HELPER_STATES, stateAfterDisconnect, isHelperState } = require("../helperstatus.js");

describe("stateAfterDisconnect", () => {
  test("a missing registration means the helper is not installed", () => {
    expect(stateAfterDisconnect("No such native application tb_unread_menubar")).toBe(
      HELPER_STATES.MISSING,
    );
  });

  test("any other error means the helper stopped", () => {
    expect(stateAfterDisconnect("Native application tried to send a message of 0 bytes")).toBe(
      HELPER_STATES.STOPPED,
    );
  });

  test("no error at all (the helper quit) means it stopped", () => {
    expect(stateAfterDisconnect("")).toBe(HELPER_STATES.STOPPED);
    expect(stateAfterDisconnect(undefined)).toBe(HELPER_STATES.STOPPED);
    expect(stateAfterDisconnect(null)).toBe(HELPER_STATES.STOPPED);
  });
});

describe("isHelperState", () => {
  test("accepts every known state", () => {
    for (const state of Object.values(HELPER_STATES)) {
      expect(isHelperState(state)).toBe(true);
    }
  });

  test("rejects anything else", () => {
    expect(isHelperState("running")).toBe(false);
    expect(isHelperState("")).toBe(false);
    expect(isHelperState(null)).toBe(false);
    expect(isHelperState(1)).toBe(false);
    expect(isHelperState({ state: "connected" })).toBe(false);
  });
});
