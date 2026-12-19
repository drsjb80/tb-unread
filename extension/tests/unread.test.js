const { isRealInbox, summarizeByAccount, buildCountsMessage } = require("../unread.js");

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

describe("summarizeByAccount", () => {
  const accounts = [
    { id: "a1", name: "Work" },
    { id: "a2", name: "Home" },
    { id: "a3", name: "News feeds" },
  ];

  test("keeps account order and skips accounts without an inbox", () => {
    const counts = [
      { accountId: "a2", newMessages: 1 },
      { accountId: "a1", newMessages: 4 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([
      { name: "Work", newMessages: 4 },
      { name: "Home", newMessages: 1 },
    ]);
  });

  test("adds up several inboxes in one account", () => {
    const counts = [
      { accountId: "a1", newMessages: 2 },
      { accountId: "a1", newMessages: 3 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([{ name: "Work", newMessages: 5 }]);
  });

  test("treats missing or bad counts as zero", () => {
    const counts = [
      { accountId: "a1", newMessages: undefined },
      { accountId: "a2", newMessages: -3 },
    ];
    expect(summarizeByAccount(accounts, counts)).toEqual([
      { name: "Work", newMessages: 0 },
      { name: "Home", newMessages: 0 },
    ]);
  });

  test("ignores counts for unknown accounts", () => {
    expect(summarizeByAccount(accounts, [{ accountId: "zz", newMessages: 9 }])).toEqual([]);
  });
});

test("buildCountsMessage wraps the summary", () => {
  expect(buildCountsMessage([])).toEqual({ type: "counts", accounts: [] });
});
