# TB Unread

A quiet macOS menu-bar reminder for Thunderbird: by default a **green**
envelope when nothing new has arrived, a **blue** one when there is new
mail. Click it to see the count per account. No notifications, no Dock
bouncing.

"New" is Thunderbird's own idea: mail that arrived since you last looked
at that inbox. Looking is enough to clear it; you don't have to read
anything.

## Options

In Thunderbird: **Tools → Add-ons and Themes → Unread Menu Bar → Options**.
Changes apply immediately.

- **New or unread mail** turns the icon on.
- **Show the number** next to the icon (only when it is above zero).
- **Colours** for "nothing to look at" and "mail to look at".

## How it works

```
Thunderbird add-on  ──native messaging (stdin)──▶  Python helper (rumps)
(extension/)                                        (host/) menu bar

{"type": "display", "color": "#007AFF", "count": 3,
 "lines": ["Work: 2 new", "Home: 1 new"]}
```

- **extension/**: a Thunderbird add-on with three permissions:
  `accountsRead`, `nativeMessaging` and `storage` (for its settings). It
  totals each account's real inboxes (it skips the unified inbox, saved
  searches and tag folders), applies your settings, and sends the helper
  exactly what to draw, only when that changes.
- **host/**: Thunderbird starts this Python helper when the add-on loads,
  and it exits when Thunderbird closes. It makes no decisions: it checks
  every field of each message (colour format, count range, line count
  and length, no control characters) and draws it. A background thread
  reads messages and hands them to the main thread through a
  `queue.Queue`, because only the main thread may update the menu bar.

## Install

```bash
./install.sh
```

Then in Thunderbird: **Tools → Add-ons and Themes → ⚙ → Install Add-on From
File…** and choose `dist/unread-menubar.xpi`.

**macOS 26 and later:** the first time the helper runs, open **System
Settings → Menu Bar → Allow in the Menu Bar** and switch on
**Thunderbird**. macOS files the icon under Thunderbird because Thunderbird
starts the helper; until it is allowed, the icon is silently hidden.

If you move this folder, run `./install.sh` again (the registration file
holds an absolute path). Thunderbird looks for that file in
`~/Library/Mozilla/NativeMessagingHosts`, not the `Application Support`
folder Firefox uses.

## Develop

```bash
.venv/bin/pytest host/tests          # Python tests
.venv/bin/flake8 --max-line-length 100 host
.venv/bin/mypy --strict host/native_messaging.py host/tb_unread_host.py
.venv/bin/pip-audit -r requirements.txt
npm install && npm test && npm run lint && npm audit
```

`package.json` overrides `glob` and `minimatch` to patched versions,
because Jest's own dependency tree still pulls in vulnerable ones
(dev-only; nothing from npm ships in the add-on).

## Troubleshooting

- **No icon at all:** check **Allow in the Menu Bar** (above). Then check
  `~/Library/Logs/tb_unread_menubar.log`: it gets a "started by
  Thunderbird" line every time the helper launches, plus any Python errors.
- **Add-on messages** appear in Thunderbird's Error Console: **Tools →
  Developer Tools → Error Console**.
- **rumps timers fire once immediately** when the app starts, then every
  interval. Keep that in mind if you add a timer.
