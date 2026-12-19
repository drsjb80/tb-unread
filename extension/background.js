// Watches every account's inbox and sends new-message counts to the
// menu-bar helper through native messaging.
/* global messenger, isRealInbox, summarizeByAccount, buildCountsMessage */

"use strict";

const HOST_NAME = "tb_unread_menubar";
const DEBOUNCE_MS = 500; // many folder events can arrive at once
const SAFETY_REFRESH_MS = 5 * 60 * 1000;

let port = messenger.runtime.connectNative(HOST_NAME);
let lastSent = "";
let refreshTimer = null;

port.onDisconnect.addListener((closedPort) => {
  const reason = closedPort.error ? closedPort.error.message : "helper quit";
  console.warn(`Unread menu bar helper disconnected: ${reason}`);
  // Don't restart it: if you quit the helper you meant it. Restarting
  // Thunderbird brings it back.
  port = null;
});

async function newMessagesIn(folder) {
  try {
    const info = await messenger.folders.getFolderInfo(folder.id);
    // "New" means arrived since you last looked at this inbox, read or not.
    return { accountId: folder.accountId, newMessages: info.newMessageCount };
  } catch (error) {
    console.warn(`Could not read inbox ${folder.id}: ${error}`);
    return null;
  }
}

async function refresh() {
  if (port === null) {
    return;
  }
  const accounts = await messenger.accounts.list(false);
  const folders = await messenger.folders.query({ specialUse: ["inbox"] });
  const inboxes = folders.filter(isRealInbox);
  const results = await Promise.all(inboxes.map(newMessagesIn));
  const counts = results.filter((result) => result !== null);

  const message = buildCountsMessage(summarizeByAccount(accounts, counts));
  const text = JSON.stringify(message);
  if (text !== lastSent && port !== null) {
    port.postMessage(message);
    lastSent = text;
  }
}

function scheduleRefresh() {
  if (refreshTimer !== null) {
    clearTimeout(refreshTimer);
  }
  refreshTimer = setTimeout(() => {
    refreshTimer = null;
    refresh().catch((error) => console.error(`Refresh failed: ${error}`));
  }, DEBOUNCE_MS);
}

messenger.folders.onFolderInfoChanged.addListener(scheduleRefresh);
messenger.folders.onCreated.addListener(scheduleRefresh);
messenger.folders.onDeleted.addListener(scheduleRefresh);
messenger.folders.onMoved.addListener(scheduleRefresh);
messenger.accounts.onCreated.addListener(scheduleRefresh);
messenger.accounts.onDeleted.addListener(scheduleRefresh);
messenger.accounts.onUpdated.addListener(scheduleRefresh);

// A slow periodic refresh in case an event is ever missed.
setInterval(scheduleRefresh, SAFETY_REFRESH_MS);
scheduleRefresh();
