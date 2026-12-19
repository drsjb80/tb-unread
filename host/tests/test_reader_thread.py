"""Tests for the background reader. They import the GUI module, so they
need rumps installed, but they never start the GUI."""

import io
import queue
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from native_messaging import Display, encode_message  # noqa: E402
from tb_unread_host import STREAM_CLOSED, read_updates  # noqa: E402

GOOD_MESSAGE = {"type": "display", "color": "#FF0000", "count": 4, "lines": ["A: 4 new"]}
GOOD_DISPLAY = Display(color=(1.0, 0.0, 0.0), count=4, lines=("A: 4 new",))


def drain(updates):
    items = []
    while not updates.empty():
        items.append(updates.get_nowait())
    return items


def test_queues_valid_display_then_closed_marker():
    updates = queue.Queue()
    read_updates(io.BytesIO(encode_message(GOOD_MESSAGE)), updates)
    assert drain(updates) == [GOOD_DISPLAY, STREAM_CLOSED]


def test_skips_bad_message_but_keeps_reading():
    stream = io.BytesIO(encode_message({"type": "bogus"}) + encode_message(GOOD_MESSAGE))
    updates = queue.Queue()
    read_updates(stream, updates)
    assert drain(updates) == [GOOD_DISPLAY, STREAM_CLOSED]


def test_stops_on_broken_stream():
    body = b"garbage"
    stream = io.BytesIO(struct.pack("=I", len(body)) + body)
    updates = queue.Queue()
    read_updates(stream, updates)
    assert drain(updates) == [STREAM_CLOSED]
