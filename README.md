# TB Unread

[![CI](https://github.com/drsjb80/tb-unread/actions/workflows/ci.yml/badge.svg)](https://github.com/drsjb80/tb-unread/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A quiet macOS menu-bar reminder for Thunderbird: by default a **green**
envelope when nothing new has arrived, a **blue** one when there is new
mail. Click it to see the count per account, and click an account to open
its inbox. No notifications, no Dock bouncing.

![The envelope: green when nothing is new, blue with an optional count when there is mail](docs/screenshots/states.webp)

![Clicking the envelope lists each account's new mail](docs/screenshots/menu.webp)

"New" is Thunderbird's own idea: mail that arrived since you last looked
at that inbox. Opening the inbox and then moving to another folder clears
it; you don't have to read anything.

## Install

**1. Install the helper first.** Add-ons can't draw in the menu bar, so a
small helper app does it. In Terminal:

```bash
brew install drsjb80/tap/tb-unread
tb-unread-setup
```

**2. Then install the add-on** from Thunderbird's **Tools → Add-ons and
Themes** (search for "Unread Menu Bar").

**3. On macOS 26 and later,** open **System Settings → Menu Bar → Allow in
the Menu Bar** and switch on the helper (listed as tb-unread or
Thunderbird).

If you installed the add-on first, its options page says the helper is
missing; install it, then click **Try again** there (no need to restart
Thunderbird).

## Options

In Thunderbird: **Tools → Add-ons and Themes → Unread Menu Bar → Options**.
Changes apply immediately. The page also warns you if the helper is not
installed or not running, with a button to start it again.

- **New or unread mail** turns the icon on.
- **Show the number** next to the icon (only when it is above zero).
- **Colors** for "nothing to look at" and "mail to look at".

![The options page: what turns the icon on, whether to show the count, and the two colors](docs/screenshots/options.webp)

## How it works

```
Thunderbird add-on  ──native messaging (stdin)──▶  Swift helper
(extension/)        ◀──────────(stdout)───────────  (helper/) menu bar

add-on to helper:  {"type": "display", "color": "#007AFF", "count": 3,
                    "lines": ["Work: 2 new", "Home: 1 new"]}
helper to add-on:  {"type": "open", "line": 1}   (you clicked "Home")
```

The add-on accepts an "open" message only if its line number is one of the
lines it last sent, and then shows that account's first inbox.

- **extension/**: a Thunderbird add-on with three permissions:
  `accountsRead`, `nativeMessaging` and `storage` (for its settings). It
  totals each account's real inboxes (it skips the unified inbox, saved
  searches and tag folders), applies your settings, and sends the helper
  exactly what to draw, only when that changes.
- **helper/**: a Swift package with no dependencies.
  - `tb-unread` is the menu-bar helper. Thunderbird starts it when the
    add-on loads, and it exits when Thunderbird closes. It makes no
    decisions: it checks every field of each message (color format, count
    range, line count and length, no control characters) and draws it. A
    background thread reads messages and hands each one, as an immutable
    value, to the main queue, because only the main thread may update the
    menu bar.
  - `tb-unread-setup` registers the helper with Thunderbird
    (`--helper /full/path/to/tb-unread`) or removes it (`--uninstall`).
  - `MailLightCore` holds all the logic that can be tested without a
    screen: framing, validation, text cleaning and the registration file.

## Install from source

Needs Apple's Command Line Tools (`xcode-select --install`).

```bash
./install.sh
```

It builds the helper, registers it, and packages the add-on. Then in
Thunderbird: **Tools → Add-ons and Themes → ⚙ → Install Add-on From
File…** and choose `dist/unread-menubar.xpi`.

**macOS 26 and later:** the first time the helper runs, open **System
Settings → Menu Bar → Allow in the Menu Bar** and switch on
**tb-unread** (it may be listed as **Thunderbird**, because Thunderbird
starts the helper). Until it is allowed, the icon is silently hidden. Each
copy of the helper you have run, such as a source build and the Homebrew
one, can get its own entry; switching on extras does no harm.

If you move this folder, run `./install.sh` again (the registration file
holds an absolute path). Thunderbird looks for that file in
`~/Library/Mozilla/NativeMessagingHosts`, not the `Application Support`
folder Firefox uses.

Building on your own Mac is also why no Apple signing or notarization is
needed: macOS only checks apps downloaded from the internet.

## Develop

```bash
swift test --package-path helper
swift format lint -r helper/Sources helper/Tests helper/Package.swift
npm install && npm test && npm run lint && npm audit
./package-xpi.sh && npx addons-linter dist/unread-menubar.xpi
```

GitHub Actions runs the add-on checks on every push and pull request
(`.github/workflows/ci.yml`), and the helper's Swift checks when `helper/`
changes (`.github/workflows/helper.yml`). Dependabot checks npm packages
and Actions weekly.

The helper checks need a macOS runner, and GitHub sometimes has none free.
If a run fails with "The job was not acquired by Runner", rerun it. You can
also start one by hand from the repository's **Actions** tab.

`package.json` overrides `glob` and `minimatch` to patched versions,
because Jest's own dependency tree still pulls in vulnerable ones
(dev-only; nothing from npm ships in the add-on).

`addons-linter` is built for Firefox, so it reports Thunderbird's
`accountsRead` permission as invalid and warns about Firefox for Android;
both can be ignored.

## Troubleshooting

- **No icon at all:** check **Allow in the Menu Bar** (above), then check
  that `~/Library/Mozilla/NativeMessagingHosts/tb_unread_menubar.json`
  exists and its `path` points at a real `tb-unread`.
- **"No such native application tb_unread_menubar"** in the Error
  Console means Thunderbird could not use the registration file: either it
  is missing (run `tb-unread-setup`), or the installed add-on's ID is not
  the one it allows (`tb-unread@drsjb80.github.io`). Thunderbird reports
  both the same way.
- **Still blue after checking every inbox:** click the envelope to see
  which account still has new mail. It is often an account you rarely
  open. Thunderbird clears "new" only when you open an inbox and then move
  to another folder.
- **Helper and add-on messages** appear in Thunderbird's Error Console:
  **Tools → Developer Tools → Error Console**.

## License

MIT. See [LICENSE](LICENSE).
