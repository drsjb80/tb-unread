"""Pure helpers for the Thunderbird native-messaging protocol.

Thunderbird talks to a native helper over stdin/stdout. Each message is
a 4-byte length (native byte order) followed by that many bytes of UTF-8
JSON. Nothing in this module touches the GUI, so it is easy to test.

The add-on makes every decision (new vs. unread, colours, whether to show
a count) and sends a "display" message saying exactly what to draw:

    {"type": "display", "color": "#34C759", "count": null,
     "lines": ["Work: 0 new", "Home: 0 new"]}
"""

from __future__ import annotations

import json
import re
import struct
import unicodedata
from dataclasses import dataclass
from typing import Any, BinaryIO

# Our messages are tiny. Refusing anything large protects the helper from
# a runaway or malformed sender trying to make it allocate lots of memory.
MAX_MESSAGE_BYTES = 64 * 1024
MAX_LINES = 100
MAX_LINE_LENGTH = 80
MAX_COUNT = 10_000_000

LENGTH_HEADER = struct.Struct("=I")  # native byte order, unsigned 32-bit
HEX_COLOR = re.compile(r"#[0-9A-Fa-f]{6}")


class ProtocolError(Exception):
    """The byte stream is broken; we can no longer trust message framing."""


class InvalidMessage(ValueError):
    """A message arrived intact but its contents are not what we expect."""


@dataclass(frozen=True)
class Display:
    """Everything the menu bar shows. Colour channels run from 0.0 to 1.0."""

    color: tuple[float, float, float]
    count: int | None  # None means "show the icon only"
    lines: tuple[str, ...]


def _read_exactly(stream: BinaryIO, size: int) -> bytes:
    data = stream.read(size)
    if data is None:
        return b""
    return data


def read_message(stream: BinaryIO) -> Any | None:
    """Read one message. Returns None when Thunderbird closes the stream."""
    header = _read_exactly(stream, LENGTH_HEADER.size)
    if len(header) == 0:
        return None
    if len(header) != LENGTH_HEADER.size:
        raise ProtocolError("stream ended in the middle of a length header")

    (length,) = LENGTH_HEADER.unpack(header)
    if length > MAX_MESSAGE_BYTES:
        raise ProtocolError(f"message of {length} bytes is too large")

    body = _read_exactly(stream, length)
    if len(body) != length:
        raise ProtocolError("stream ended in the middle of a message")

    try:
        return json.loads(body.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise ProtocolError(f"message is not valid UTF-8 JSON: {error}") from error


def encode_message(message: Any) -> bytes:
    """Frame a message the way Thunderbird does (used by the tests)."""
    body = json.dumps(message).encode("utf-8")
    return LENGTH_HEADER.pack(len(body)) + body


def clean_text(raw_text: str) -> str:
    """Make text safe and short enough to show in a menu.

    Control and formatting characters (newlines, bidirectional overrides
    and so on) are removed so a strange account name cannot disguise
    itself or break the menu layout.
    """
    visible = []
    for character in raw_text:
        category = unicodedata.category(character)
        if category.startswith("C"):  # Cc, Cf, Cs, Co, Cn
            continue
        visible.append(character)
    text = " ".join("".join(visible).split())  # collapse runs of whitespace
    if len(text) > MAX_LINE_LENGTH:
        text = text[: MAX_LINE_LENGTH - 1] + "\u2026"
    return text or "(blank)"


def parse_color(value: Any) -> tuple[float, float, float]:
    """Turn "#RRGGBB" into three channels between 0.0 and 1.0."""
    if not isinstance(value, str) or not HEX_COLOR.fullmatch(value):
        raise InvalidMessage("color must look like #RRGGBB")
    red = int(value[1:3], 16) / 255
    green = int(value[3:5], 16) / 255
    blue = int(value[5:7], 16) / 255
    return (red, green, blue)


def parse_count(value: Any) -> int | None:
    if value is None:
        return None
    # bool is a subclass of int in Python, so rule it out explicitly.
    if isinstance(value, bool) or not isinstance(value, int):
        raise InvalidMessage("count must be a whole number or null")
    if value < 0 or value > MAX_COUNT:
        raise InvalidMessage("count is out of range")
    return value


def make_unique(lines: list[str]) -> list[str]:
    """The menu library keys items by their text, so repeated lines would
    overwrite each other. Number the repeats instead."""
    unique: list[str] = []
    for line in lines:
        candidate = line
        copy_number = 2
        while candidate in unique:
            candidate = f"{line} ({copy_number})"
            copy_number += 1
        unique.append(candidate)
    return unique


def parse_lines(value: Any) -> tuple[str, ...]:
    if not isinstance(value, list):
        raise InvalidMessage("lines must be a list")
    if len(value) > MAX_LINES:
        raise InvalidMessage("too many lines")
    cleaned = []
    for line in value:
        if not isinstance(line, str):
            raise InvalidMessage("each line must be a string")
        cleaned.append(clean_text(line))
    return tuple(make_unique(cleaned))


def parse_display(message: Any) -> Display:
    """Validate a 'display' message and return what to draw."""
    if not isinstance(message, dict):
        raise InvalidMessage("message must be an object")
    if message.get("type") != "display":
        raise InvalidMessage("unknown message type")
    return Display(
        color=parse_color(message.get("color")),
        count=parse_count(message.get("count")),
        lines=parse_lines(message.get("lines")),
    )
