const {
  isRealInbox,
  countFromFolderInfo,
  summarizeByAccount,
  totalCount,
  buildDisplayMessage,
  parseOpenRequest,
  firstInboxId,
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
      { accountId: "a1", name: "Work", count: 4 },
      { accountId: "a2", name: "Home", count: 1 },
    ]);
  });

  test("adds up several inboxes in one account", () => {
    const counts = [
      { accountId: "a1", count: 2 },
      { accountId: "a1", count: 3 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([
      { accountId: "a1", name: "Work", count: 5 },
    ]);
  });

  test("treats missing or bad counts as zero", () => {
    const counts = [
      { accountId: "a1", count: undefined },
      { accountId: "a2", count: -3 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([
      { accountId: "a1", name: "Work", count: 0 },
      { accountId: "a2", name: "Home", count: 0 },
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

  test("uses the idle color and no count when there is nothing", () => {
    expect(buildDisplayMessage(nothing, DEFAULT_SETTINGS)).toEqual({
      type: "display",
      color: DEFAULT_SETTINGS.idleColor,
      count: null,
      lines: ["Work: 0 new"],
    });
  });

  test("uses the alert color when there is something", () => {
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

  test("uses the chosen colors", () => {
    const settings = { ...DEFAULT_SETTINGS, idleColor: "#111111", alertColor: "#222222" };
    expect(buildDisplayMessage(nothing, settings).color).toBe("#111111");
    expect(buildDisplayMessage(something, settings).color).toBe("#222222");
  });
});

describe("parseOpenRequest", () => {
  test("returns the line number of a valid request", () => {
    expect(parseOpenRequest({ type: "open", line: 0 }, 3)).toBe(0);
    expect(parseOpenRequest({ type: "open", line: 2 }, 3)).toBe(2);
  });

  test("rejects anything that is not an open request", () => {
    expect(parseOpenRequest(null, 3)).toBeNull();
    expect(parseOpenRequest("open", 3)).toBeNull();
    expect(parseOpenRequest([], 3)).toBeNull();
    expect(parseOpenRequest({ type: "display", line: 0 }, 3)).toBeNull();
    expect(parseOpenRequest({ line: 0 }, 3)).toBeNull();
  });

  test("rejects line numbers that are not whole numbers", () => {
    expect(parseOpenRequest({ type: "open" }, 3)).toBeNull();
    expect(parseOpenRequest({ type: "open", line: "1" }, 3)).toBeNull();
    expect(parseOpenRequest({ type: "open", line: 1.5 }, 3)).toBeNull();
    expect(parseOpenRequest({ type: "open", line: NaN }, 3)).toBeNull();
    expect(parseOpenRequest({ type: "open", line: true }, 3)).toBeNull();
  });

  test("rejects line numbers outside the menu", () => {
    expect(parseOpenRequest({ type: "open", line: -1 }, 3)).toBeNull();
    expect(parseOpenRequest({ type: "open", line: 3 }, 3)).toBeNull();
    expect(parseOpenRequest({ type: "open", line: 0 }, 0)).toBeNull();
  });
});

describe("firstInboxId", () => {
  const inboxes = [
    { id: "f1", accountId: "a1" },
    { id: "f2", accountId: "a2" },
    { id: "f3", accountId: "a2" },
  ];

  test("finds the account's inbox", () => {
    expect(firstInboxId(inboxes, "a1")).toBe("f1");
  });

  test("uses the first inbox when an account has several", () => {
    expect(firstInboxId(inboxes, "a2")).toBe("f2");
  });

  test("returns null for an account without an inbox", () => {
    expect(firstInboxId(inboxes, "zz")).toBeNull();
    expect(firstInboxId([], "a1")).toBeNull();
  });
});
