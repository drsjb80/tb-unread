# addons.thunderbird.net listing

Text to paste into the add-on's listing and the reviewer notes when
submitting a new version.

## Name

Unread Menu Bar

## Summary (250 characters or fewer)

A quiet mail light for the macOS menu bar. The envelope is green when
nothing is new and blue when new mail arrives in any inbox. No
notifications, no Dock bouncing. Requires a small free helper app installed
with Homebrew.

## Description

Unread Menu Bar puts a small envelope in your Mac's menu bar that changes
color when new mail arrives in any of your Thunderbird inboxes. It's a
reminder to look, not an alert: no Notification Center banners, no sounds,
no bouncing Dock icon.

**Features**

- Green when nothing is new, blue when something is (you choose the colors)
- Count "new" mail (arrived since you last visited the inbox) or all unread
  mail
- Optional count next to the icon
- Click the envelope to see which accounts have mail, then click an
  account to open its inbox

**Requirements: macOS only.** Add-ons can't draw in the menu bar themselves,
so a small open-source helper does it. **Install the helper first,** once,
with Homebrew:

```
brew install drsjb80/tap/tb-unread
tb-unread-setup
```

Then install this add-on. If the helper is missing, the add-on's options
page says so; after installing it, click **Try again** there. On macOS 26
and later, turn on the helper (listed as tb-unread or Thunderbird) under
**System Settings → Menu Bar → Allow in the Menu Bar**.

**"New" vs. unread:** Thunderbird marks mail as no longer new when you open
an inbox and then move to another folder. If the light stays blue, click it
to see which account still has new mail.

Source code and help: https://github.com/drsjb80/tb-unread

## Other fields

- **Categories:** Message and News Reading (plus Appearance, if a second is
  allowed). Check the exact names on the site.
- **License:** MIT
- **Homepage:** https://github.com/drsjb80/tb-unread
- **Support:** https://github.com/drsjb80/tb-unread/issues

## Notes to reviewer

This add-on talks to a native messaging host, `tb_unread_menubar`, which
draws the menu-bar icon. The host isn't bundled. Users build it from source
with Homebrew (`brew install drsjb80/tap/tb-unread`). Its Swift source is in
the same repository: https://github.com/drsjb80/tb-unread (the `helper/`
directory).

**Permissions**

- `accountsRead`: lists accounts and their inboxes and reads each inbox's new
  or unread count (`folders.getFolderInfo`). The add-on never reads
  messages, headers or bodies.
- `nativeMessaging`: sends the display state to the helper.
- `storage`: saves the options (count mode, show count, two colors).

**Data sent to the helper:** only a color, an optional total, and one line
per account, like "Work: 2 new". The add-on and helper make no network
requests and collect no data (`data_collection_permissions: none`). The
helper validates and size-limits every message it receives.

**Code:** plain, unminified JavaScript with no bundler or third-party
libraries, so no separate source upload is needed. addons-linter shows two
warnings:

- `accountsRead` "invalid": it checks against Firefox's permission list, and
  this is a valid Thunderbird permission.
- Firefox for Android minimum version: doesn't apply to Thunderbird.

**To test without macOS:** the add-on loads and its options page works. If
the helper isn't installed, the Error Console shows one "No such native
application" warning and the add-on stays idle.
