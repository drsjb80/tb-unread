const { DEFAULT_SETTINGS, isHexColor, normalizeSettings } = require("../settings.js");

describe("isHexColor", () => {
  test("accepts #RRGGBB in either case", () => {
    expect(isHexColor("#34c759")).toBe(true);
    expect(isHexColor("#34C759")).toBe(true);
  });

  test.each([undefined, null, 5, "", "red", "#123", "#1234567", "#GGGGGG", "#123456 "])(
    "rejects %p",
    (value) => {
      expect(isHexColor(value)).toBe(false);
    },
  );
});

describe("normalizeSettings", () => {
  test("returns the defaults for nothing stored", () => {
    expect(normalizeSettings({})).toEqual(DEFAULT_SETTINGS);
    expect(normalizeSettings(undefined)).toEqual(DEFAULT_SETTINGS);
    expect(normalizeSettings(null)).toEqual(DEFAULT_SETTINGS);
  });

  test("keeps valid values and upper-cases colours", () => {
    const raw = { mode: "unread", showCount: true, idleColor: "#aabbcc", alertColor: "#ddeeff" };
    expect(normalizeSettings(raw)).toEqual({
      mode: "unread",
      showCount: true,
      idleColor: "#AABBCC",
      alertColor: "#DDEEFF",
    });
  });

  test("replaces each bad value with its default", () => {
    const raw = { mode: "everything", showCount: "yes", idleColor: "green", alertColor: 7 };
    expect(normalizeSettings(raw)).toEqual(DEFAULT_SETTINGS);
  });

  test("ignores unknown keys", () => {
    expect(normalizeSettings({ extra: "x" })).toEqual(DEFAULT_SETTINGS);
  });

  test("defaults are frozen so nothing can change them by accident", () => {
    expect(Object.isFrozen(DEFAULT_SETTINGS)).toBe(true);
  });
});
