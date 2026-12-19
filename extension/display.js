// Pure helpers that turn Thunderbird folder data plus the user's settings
// into the "display" message for the menu-bar helper. No Thunderbird APIs
// are used here, so the logic can be tested with Jest.

"use strict";

// A real per-account inbox, not the unified inbox, a saved search or a tag view.
function isRealInbox(folder) {
  if (folder.isUnified || folder.isVirtual || folder.isTag) {
    return false;
  }
  const specialUse = Array.isArray(folder.specialUse) ? folder.specialUse : [];
  return specialUse.includes("inbox");
}

// Pick the number the user asked for from a folder's info.
function countFromFolderInfo(info, mode) {
  if (mode === "unread") {
    return info.unreadMessageCount;
  }
  return info.newMessageCount;
}

function safeCount(value) {
  return Number.isInteger(value) && value > 0 ? value : 0;
}

// accounts: [{ id, name }] in Thunderbird's account order.
// inboxCounts: [{ accountId, count }], possibly several per account.
// Returns [{ accountId, name, count }] for every account that has an inbox,
// in the same order as the menu lines.
function summarizeByAccount(accounts, inboxCounts) {
  const totals = new Map();
  for (const entry of inboxCounts) {
    const previous = totals.get(entry.accountId) || 0;
    totals.set(entry.accountId, previous + safeCount(entry.count));
  }

  const summary = [];
  for (const account of accounts) {
    if (totals.has(account.id)) {
      summary.push({
        accountId: account.id,
        name: String(account.name),
        count: totals.get(account.id),
      });
    }
  }
  return summary;
}

function totalCount(summary) {
  let total = 0;
  for (const account of summary) {
    total += account.count;
  }
  return total;
}

// settings must already be normalized (see settings.js).
function buildDisplayMessage(summary, settings) {
  const total = totalCount(summary);
  const lines = summary.map((account) => `${account.name}: ${account.count} ${settings.mode}`);
  return {
    type: "display",
    color: total > 0 ? settings.alertColor : settings.idleColor,
    count: settings.showCount && total > 0 ? total : null,
    lines,
  };
}

// The helper sends {"type": "open", "line": N} when you click account line
// N in its menu. Returns N if the request is well formed and N is one of
// the lineCount lines last sent, otherwise null. Nothing else is trusted.
function parseOpenRequest(message, lineCount) {
  if (message === null || typeof message !== "object" || Array.isArray(message)) {
    return null;
  }
  if (message.type !== "open") {
    return null;
  }
  const line = message.line;
  if (!Number.isInteger(line) || line < 0 || line >= lineCount) {
    return null;
  }
  return line;
}

// inboxes: [{ id, accountId }]. An account can have more than one inbox;
// open the first, which is the one Thunderbird lists first.
function firstInboxId(inboxes, accountId) {
  const inbox = inboxes.find((folder) => folder.accountId === accountId);
  return inbox ? inbox.id : null;
}

if (typeof module !== "undefined") {
  module.exports = {
    isRealInbox,
    countFromFolderInfo,
    summarizeByAccount,
    totalCount,
    buildDisplayMessage,
    parseOpenRequest,
    firstInboxId,
  };
}
