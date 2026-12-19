"""Tests for the background reader. They import the GUI module, so they
need rumps installed, but they never start the GUI."""

import io
import queue
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from native_messaging import AccountCount, encode_message  # noqa: E402
from tb_unread_host import STREAM_CLOSED, read_updates  # noqa: E402


def drain(updates):
    items = []
    while not updates.empty():
        items.append(updates.get_nowait())
    return items


def test_queues_valid_counts_then_closed_marker():
    stream = io.BytesIO(
        encode_message({"type": "counts", "accounts": [{"name": "A", "newMessages": 4}]})
    )
    updates = queue.Queue()
    read_updates(stream, updates)
    assert drain(updates) == [(AccountCount("A", 4),), STREAM_CLOSED]


def test_skips_bad_message_but_keeps_reading():
    stream = io.BytesIO(
        encode_message({"type": "bogus"})
        + encode_message({"type": "counts", "accounts": []})
    )
    updates = queue.Queue()
    read_updates(stream, updates)
    assert drain(updates) == [(), STREAM_CLOSED]


def test_stops_on_broken_stream():
    body = b"garbage"
    stream = io.BytesIO(struct.pack("=I", len(body)) + body)
    updates = queue.Queue()
    read_updates(stream, updates)
    assert drain(updates) == [STREAM_CLOSED]
