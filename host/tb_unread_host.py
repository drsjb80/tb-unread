"""Menu-bar helper that shows Thunderbird's mail status.

Thunderbird starts this program itself (native messaging) and tells it on
stdin exactly what to show: an icon colour, an optional count, and the
lines of the menu. It lives exactly as long as Thunderbird keeps the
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
from typing import BinaryIO, TypeAlias

import AppKit  # type: ignore[import-untyped]  # installed with rumps (PyObjC)
import rumps  # type: ignore[import-untyped]

from native_messaging import (
    Display,
    InvalidMessage,
    ProtocolError,
    parse_display,
    read_message,
)

POLL_SECONDS = 0.5
ICON_POINT_SIZE = 18  # menu-bar symbols are usually about 13-15 points
STREAM_CLOSED = None  # queued by the reader when Thunderbird disconnects

# Shown until the add-on's first message arrives.
WAITING = Display(color=(0.6, 0.6, 0.6), count=None, lines=("Waiting for Thunderbird\u2026",))

UpdateQueue: TypeAlias = "queue.Queue[Display | None]"


def log(text: str) -> None:
    # stdout is the channel back to Thunderbird, so never print there.
    print(f"tb_unread_host: {text}", file=sys.stderr, flush=True)


def read_updates(stream: BinaryIO, updates: UpdateQueue) -> None:
    """Background thread: turn incoming messages into queued updates."""
    try:
        while True:
            message = read_message(stream)
            if message is None:
                break
            try:
                updates.put(parse_display(message))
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


def envelope_icon(rgb: tuple[float, float, float]) -> AppKit.NSImage:
    """A filled envelope symbol in the given colour."""
    red, green, blue = rgb
    color = AppKit.NSColor.colorWithSRGBRed_green_blue_alpha_(red, green, blue, 1.0)
    size = AppKit.NSImageSymbolConfiguration.configurationWithPointSize_weight_(
        ICON_POINT_SIZE, AppKit.NSFontWeightRegular
    )
    colors = AppKit.NSImageSymbolConfiguration.configurationWithPaletteColors_([color])
    symbol = AppKit.NSImage.imageWithSystemSymbolName_accessibilityDescription_(
        "envelope.fill", "Thunderbird mail"
    )
    image = symbol.imageWithSymbolConfiguration_(
        size.configurationByApplyingConfiguration_(colors)
    )
    # Template images are drawn in the menu bar's own black/white colour;
    # turning that off keeps the chosen colour.
    image.setTemplate_(False)
    return image


class MailStatusApp(rumps.App):  # type: ignore[misc]
    def __init__(self, updates: UpdateQueue) -> None:
        super().__init__("TB Unread", quit_button=None)
        self.updates = updates
        self.show(WAITING)
        self.timer = rumps.Timer(self.check_for_updates, POLL_SECONDS)
        self.timer.start()

    def show_icon(self, rgb: tuple[float, float, float]) -> None:
        # rumps has no API for a coloured symbol image, so we hand it our
        # own NSImage through the attribute its status bar code reads.
        self._icon_nsimage = envelope_icon(rgb)
        if hasattr(self, "_nsapp"):  # only exists once the app is running
            self._nsapp.setStatusBarIcon()

    def show(self, display: Display) -> None:
        self.show_icon(display.color)
        self.title = None if display.count is None else str(display.count)
        self.menu.clear()
        for line in display.lines or ("No inboxes found",):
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
            self.show(latest)


def hide_dock_icon() -> None:
    # "Accessory" apps appear only in the menu bar: no Dock icon.
    application = AppKit.NSApplication.sharedApplication()
    application.setActivationPolicy_(AppKit.NSApplicationActivationPolicyAccessory)


def main() -> None:
    updates: UpdateQueue = queue.Queue()
    reader = threading.Thread(
        target=read_updates, args=(sys.stdin.buffer, updates), daemon=True
    )
    reader.start()
    hide_dock_icon()
    MailStatusApp(updates).run()


if __name__ == "__main__":
    main()
