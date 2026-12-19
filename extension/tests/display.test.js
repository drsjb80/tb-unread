const {
  isRealInbox,
  countFromFolderInfo,
  summarizeByAccount,
  totalCount,
  buildDisplayMessage,
} = require("../display.js");
const { DEFAULT_SETTINGS } = require("../settings.js");

describe("isRealInbox", () => {
  test("accepts an ordinary inbox", () => {
    expect(isRealInbox({ specialUse: ["inbox"] })).toBe(true);
  });

  test("rejects the unified inbox, saved searches and tag folders", () => {
    expect(isRealInbox({ specialUse: ["inbox"], isUnified: true })).toBe(false);
    expect(isRealInbox({ specialUse: ["inbox"], isVirtual: true })).toBe(false);
    expect(isRealInbox({ specialUse: ["inbox"], isTag: true })).toBe(false);
  });

  test("rejects other folders and folders without specialUse", () => {
    expect(isRealInbox({ specialUse: ["sent"] })).toBe(false);
    expect(isRealInbox({})).toBe(false);
  });
});

describe("countFromFolderInfo", () => {
  const info = { newMessageCount: 2, unreadMessageCount: 9 };

  test("uses the new count in new mode", () => {
    expect(countFromFolderInfo(info, "new")).toBe(2);
  });

  test("uses the unread count in unread mode", () => {
    expect(countFromFolderInfo(info, "unread")).toBe(9);
  });
});

describe("summarizeByAccount", () => {
  const accounts = [
    { id: "a1", name: "Work" },
    { id: "a2", name: "Home" },
    { id: "a3", name: "News feeds" },
  ];

  test("keeps account order and skips accounts without an inbox", () => {
    const counts = [
      { accountId: "a2", count: 1 },
      { accountId: "a1", count: 4 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([
      { name: "Work", count: 4 },
      { name: "Home", count: 1 },
    ]);
  });

  test("adds up several inboxes in one account", () => {
    const counts = [
      { accountId: "a1", count: 2 },
      { accountId: "a1", count: 3 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([{ name: "Work", count: 5 }]);
  });

  test("treats missing or bad counts as zero", () => {
    const counts = [
      { accountId: "a1", count: undefined },
      { accountId: "a2", count: -3 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([
      { name: "Work", count: 0 },
      { name: "Home", count: 0 },
    ]);
  });

  test("ignores counts for unknown accounts", () => {
    expect(summarizeByAccount(accounts, [{ accountId: "zz", count: 9 }])).toEqual([]);
  });
});

test("totalCount adds every account", () => {
  expect(totalCount([{ count: 2 }, { count: 3 }])).toBe(5);
  expect(totalCount([])).toBe(0);
});

describe("buildDisplayMessage", () => {
  const nothing = [{ name: "Work", count: 0 }];
  const something = [
    { name: "Work", count: 2 },
    { name: "Home", count: 1 },
  ];

  test("uses the idle colour and no count when there is nothing", () => {
    expect(buildDisplayMessage(nothing, DEFAULT_SETTINGS)).toEqual({
      type: "display",
      color: DEFAULT_SETTINGS.idleColor,
      count: null,
      lines: ["Work: 0 new"],
    });
  });

  test("uses the alert colour when there is something", () => {
    const message = buildDisplayMessage(something, DEFAULT_SETTINGS);
    expect(message.color).toBe(DEFAULT_SETTINGS.alertColor);
    expect(message.count).toBeNull();
  });

  test("shows the total only when asked and above zero", () => {
    const settings = { ...DEFAULT_SETTINGS, showCount: true };
    expect(buildDisplayMessage(something, settings).count).toBe(3);
    expect(buildDisplayMessage(nothing, settings).count).toBeNull();
  });

  test("labels lines with the chosen mode", () => {
    const settings = { ...DEFAULT_SETTINGS, mode: "unread" };
    expect(buildDisplayMessage(something, settings).lines).toEqual([
      "Work: 2 unread",
      "Home: 1 unread",
    ]);
  });

  test("uses the chosen colours", () => {
    const settings = { ...DEFAULT_SETTINGS, idleColor: "#111111", alertColor: "#222222" };
    expect(buildDisplayMessage(nothing, settings).color).toBe("#111111");
    expect(buildDisplayMessage(something, settings).color).toBe("#222222");
  });
});
