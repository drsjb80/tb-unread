// Watches every account's inbox and tells the menu-bar helper, through
// native messaging, exactly what to show.
/* global messenger, DEFAULT_SETTINGS, normalizeSettings, isRealInbox,
   countFromFolderInfo, summarizeByAccount, buildDisplayMessage,
   parseOpenRequest, firstInboxId, HELPER_STATES, stateAfterDisconnect */

"use strict";

const HOST_NAME = "tb_unread_menubar";
const DEBOUNCE_MS = 500; // many folder events can arrive at once
const SAFETY_REFRESH_MS = 5 * 60 * 1000;

let port = null;
let helperState = HELPER_STATES.CONNECTED;
let lastSent = "";
let refreshTimer = null;
// The account behind each menu line, in the order last sent to the helper,
// and the inboxes seen then: what a click on line N refers to.
let lastAccountIds = [];
let lastInboxes = [];

// Start the helper. A missing helper is not an error here: Thunderbird
// reports it later, through onDisconnect.
function connectHelper() {
  port = messenger.runtime.connectNative(HOST_NAME);
  helperState = HELPER_STATES.CONNECTED;
  lastSent = ""; // a new helper has drawn nothing yet
  port.onMessage.addListener(onHelperMessage);
  port.onDisconnect.addListener(onHelperDisconnect);
  announceHelperState();
}

function onHelperDisconnect(closedPort) {
  if (closedPort !== port) {
    return; // an older connection, already replaced
  }
  const errorMessage = closedPort.error ? closedPort.error.message : "";
  console.warn(`Unread menu bar helper disconnected: ${errorMessage || "helper quit"}`);
  // Don't restart it on our own: if you quit the helper you meant it. The
  // options page offers to start it again.
  port = null;
  helperState = stateAfterDisconnect(errorMessage);
  announceHelperState();
}

// Tell an open options page; when none is open nobody is listening, and
// sendMessage rejects, which is fine.
function announceHelperState() {
  messenger.runtime
    .sendMessage({ type: "helperState", state: helperState })
    .catch(() => {});
}

// Requests from the options page. Only this add-on's own pages can send
// them, but check the shape anyway and ignore anything unexpected.
function onPageMessage(message) {
  if (message === null || typeof message !== "object") {
    return undefined;
  }
  if (message.type === "getHelperState") {
    return Promise.resolve({ state: helperState });
  }
  if (message.type === "startHelper") {
    if (port === null) {
      connectHelper();
      scheduleRefresh();
    }
    return Promise.resolve({ state: helperState });
  }
  return undefined;
}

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
messenger.runtime.onMessage.addListener(onPageMessage);

// A slow periodic refresh in case an event is ever missed.
setInterval(scheduleRefresh, SAFETY_REFRESH_MS);
connectHelper();
scheduleRefresh();
