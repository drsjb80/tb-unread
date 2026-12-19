// Watches every account's inbox and tells the menu-bar helper, through
// native messaging, exactly what to show.
/* global messenger, DEFAULT_SETTINGS, normalizeSettings, isRealInbox,
   countFromFolderInfo, summarizeByAccount, buildDisplayMessage,
   parseOpenRequest, firstInboxId */

"use strict";

const HOST_NAME = "tb_unread_menubar";
const DEBOUNCE_MS = 500; // many folder events can arrive at once
const SAFETY_REFRESH_MS = 5 * 60 * 1000;

let port = messenger.runtime.connectNative(HOST_NAME);
let lastSent = "";
let refreshTimer = null;
// The account behind each menu line, in the order last sent to the helper,
// and the inboxes seen then: what a click on line N refers to.
let lastAccountIds = [];
let lastInboxes = [];

port.onMessage.addListener(onHelperMessage);
port.onDisconnect.addListener((closedPort) => {
  const reason = closedPort.error ? closedPort.error.message : "helper quit";
  console.warn(`Unread menu bar helper disconnected: ${reason}`);
  // Don't restart it: if you quit the helper you meant it. Restarting
  // Thunderbird brings it back.
  port = null;
});

async function loadSettings() {
  const stored = await messenger.storage.local.get(Object.keys(DEFAULT_SETTINGS));
  return normalizeSettings(stored);
}

async function countIn(folder, mode) {
  try {
    const info = await messenger.folders.getFolderInfo(folder.id);
    return { accountId: folder.accountId, count: countFromFolderInfo(info, mode) };
  } catch (error) {
    console.warn(`Could not read inbox ${folder.id}: ${error}`);
    return null;
  }
}

async function refresh() {
  if (port === null) {
    return;
  }
  const settings = await loadSettings();
  const accounts = await messenger.accounts.list(false);
  const folders = await messenger.folders.query({ specialUse: ["inbox"] });
  const inboxes = folders.filter(isRealInbox);
  const results = await Promise.all(inboxes.map((folder) => countIn(folder, settings.mode)));
  const counts = results.filter((result) => result !== null);

  const summary = summarizeByAccount(accounts, counts);
  const message = buildDisplayMessage(summary, settings);
  const text = JSON.stringify(message);
  if (text !== lastSent && port !== null) {
    port.postMessage(message);
    lastSent = text;
    lastAccountIds = summary.map((account) => account.accountId);
    lastInboxes = inboxes.map((folder) => ({ id: folder.id, accountId: folder.accountId }));
  }
}

// Show the folder in the main mail tab (or a new one) and bring it forward.
async function showFolder(folderId) {
  const mailTabs = await messenger.mailTabs.query({});
  const tab = mailTabs.find((candidate) => candidate.active) || mailTabs[0];
  if (tab === undefined) {
    await messenger.mailTabs.create({ displayedFolder: folderId });
    return;
  }
  await messenger.mailTabs.update(tab.id, { displayedFolder: folderId });
  await messenger.tabs.update(tab.id, { active: true });
  await messenger.windows.update(tab.windowId, { focused: true });
}

// The helper says an account line was clicked: open that account's inbox.
function onHelperMessage(message) {
  const line = parseOpenRequest(message, lastAccountIds.length);
  if (line === null) {
    console.warn("Ignored a malformed message from the menu bar helper");
    return;
  }
  const folderId = firstInboxId(lastInboxes, lastAccountIds[line]);
  if (folderId === null) {
    return;
  }
  showFolder(folderId).catch((error) => console.error(`Could not open the inbox: ${error}`));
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
// Settings changed on the options page: redraw right away.
messenger.storage.onChanged.addListener(scheduleRefresh);

// A slow periodic refresh in case an event is ever missed.
setInterval(scheduleRefresh, SAFETY_REFRESH_MS);
scheduleRefresh();
