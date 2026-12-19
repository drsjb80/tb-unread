"""Menu-bar helper that shows whether Thunderbird has new mail.

Thunderbird starts this program itself (native messaging) and feeds it
counts on stdin. It lives exactly as long as Thunderbird keeps the
connection open.

Threading: macOS only allows the GUI to be changed from the main thread.
A background thread reads stdin and puts updates on a thread-safe queue;
a timer running on the main thread takes them off and updates the menu.
"""

from __future__ import annotations

import queue
import subprocess
import sys
import threading
from typing import BinaryIO

import AppKit  # type: ignore[import-untyped]  # installed with rumps (PyObjC)
import rumps  # type: ignore[import-untyped]

from native_messaging import (
    AccountCount,
    InvalidMessage,
    ProtocolError,
    format_menu_lines,
    has_new_mail,
    parse_counts,
    read_message,
)

POLL_SECONDS = 0.5
ICON_POINT_SIZE = 18  # menu-bar symbols are usually about 13-15 points
STREAM_CLOSED = None  # queued by the reader when Thunderbird disconnects


def log(text: str) -> None:
    # stdout is the channel back to Thunderbird, so never print there.
    # stderr shows up in Thunderbird's Error Console.
    print(f"tb_unread_host: {text}", file=sys.stderr, flush=True)


def read_updates(stream: BinaryIO, updates: "queue.Queue[tuple[AccountCount, ...] | None]") -> None:
    """Background thread: turn incoming messages into queued count updates."""
    try:
        while True:
            message = read_message(stream)
            if message is None:
                break
            try:
                updates.put(parse_counts(message))
            except InvalidMessage as error:
                log(f"ignored a bad message: {error}")
    except ProtocolError as error:
        log(f"stopping, the connection is broken: {error}")
    finally:
        updates.put(STREAM_CLOSED)


def open_thunderbird(_sender: object = None) -> None:
    # Fixed argument list and no shell, so nothing from a message can
    # ever end up in this command.
    subprocess.run(["open", "-a", "Thunderbird"], check=False)


def envelope_icon(new_mail: bool) -> AppKit.NSImage:
    """A filled envelope symbol: blue when there is new mail, else green."""
    if new_mail:
        color = AppKit.NSColor.systemBlueColor()
        description = "New mail"
    else:
        color = AppKit.NSColor.systemGreenColor()
        description = "No new mail"

    size = AppKit.NSImageSymbolConfiguration.configurationWithPointSize_weight_(
        ICON_POINT_SIZE, AppKit.NSFontWeightRegular
    )
    colors = AppKit.NSImageSymbolConfiguration.configurationWithPaletteColors_([color])
    symbol = AppKit.NSImage.imageWithSystemSymbolName_accessibilityDescription_(
        "envelope.fill", description
    )
    image = symbol.imageWithSymbolConfiguration_(
        size.configurationByApplyingConfiguration_(colors)
    )
    # Template images are drawn in the menu bar's own black/white colour;
    # turning that off keeps our green and blue.
    image.setTemplate_(False)
    return image


class UnreadApp(rumps.App):  # type: ignore[misc]
    def __init__(self, updates: "queue.Queue[tuple[AccountCount, ...] | None]") -> None:
        super().__init__("TB Unread", quit_button=None)
        self.updates = updates
        self.show_counts(())
        self.timer = rumps.Timer(self.check_for_updates, POLL_SECONDS)
        self.timer.start()

    def show_icon(self, new_mail: bool) -> None:
        # rumps has no API for a coloured symbol image, so we hand it our
        # own NSImage through the attribute its status bar code reads.
        self._icon_nsimage = envelope_icon(new_mail)
        if hasattr(self, "_nsapp"):  # only exists once the app is running
            self._nsapp.setStatusBarIcon()

    def show_counts(self, counts: tuple[AccountCount, ...]) -> None:
        self.show_icon(has_new_mail(counts))
        self.menu.clear()
        lines = format_menu_lines(counts) or ["No inboxes found"]
        for line in lines:
            self.menu.add(rumps.MenuItem(line, callback=open_thunderbird))
        self.menu.add(rumps.separator)
        self.menu.add(rumps.MenuItem("Open Thunderbird", callback=open_thunderbird))
        # We rebuild the whole menu, so we add our own Quit item rather
        # than using the one rumps manages.
        self.menu.add(rumps.MenuItem("Quit", callback=rumps.quit_application))

    def check_for_updates(self, _timer: object) -> None:
        # Runs on the main thread. Only the newest update matters, so
        # drain the queue and show the last one.
        latest = None
        while True:
            try:
                item = self.updates.get_nowait()
            except queue.Empty:
                break
            if item is STREAM_CLOSED:
                rumps.quit_application()
                return
            latest = item
        if latest is not None:
            self.show_counts(latest)


def hide_dock_icon() -> None:
    # "Accessory" apps appear only in the menu bar: no Dock icon.
    application = AppKit.NSApplication.sharedApplication()
    application.setActivationPolicy_(AppKit.NSApplicationActivationPolicyAccessory)


def main() -> None:
    updates: "queue.Queue[tuple[AccountCount, ...] | None]" = queue.Queue()
    reader = threading.Thread(
        target=read_updates, args=(sys.stdin.buffer, updates), daemon=True
    )
    reader.start()
    hide_dock_icon()
    UnreadApp(updates).run()


if __name__ == "__main__":
    main()
