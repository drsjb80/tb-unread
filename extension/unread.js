// Pure helpers for turning Thunderbird folder data into the message we
// send to the menu-bar helper. No Thunderbird APIs are used here, so the
// logic can be tested with Jest.

"use strict";

// A real per-account inbox, not the unified inbox, a saved search or a tag view.
function isRealInbox(folder) {
  if (folder.isUnified || folder.isVirtual || folder.isTag) {
    return false;
  }
  const specialUse = Array.isArray(folder.specialUse) ? folder.specialUse : [];
  return specialUse.includes("inbox");
}

// accounts: [{ id, name }] in Thunderbird's account order.
// inboxCounts: [{ accountId, newMessages }], possibly several per account.
// Returns [{ name, newMessages }] for every account that has an inbox.
function summarizeByAccount(accounts, inboxCounts) {
  const totals = new Map();
  for (const entry of inboxCounts) {
    const count = entry.newMessages;
    const safeCount = Number.isInteger(count) && count > 0 ? count : 0;
    totals.set(entry.accountId, (totals.get(entry.accountId) || 0) + safeCount);
  }

  const summary = [];
  for (const account of accounts) {
    if (totals.has(account.id)) {
      summary.push({ name: String(account.name), newMessages: totals.get(account.id) });
    }
  }
  return summary;
}

function buildCountsMessage(summary) {
  return { type: "counts", accounts: summary };
}

if (typeof module !== "undefined") {
  module.exports = { isRealInbox, summarizeByAccount, buildCountsMessage };
}
