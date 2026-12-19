"""Pure helpers for the Thunderbird native-messaging protocol.

Thunderbird talks to a native helper over stdin/stdout. Each message is
a 4-byte length (native byte order) followed by that many bytes of UTF-8
JSON. Nothing in this module touches the GUI, so it is easy to test.
"""

from __future__ import annotations

import json
import struct
import unicodedata
from dataclasses import dataclass
from typing import Any, BinaryIO

# Our messages are tiny. Refusing anything large protects the helper from
# a runaway or malformed sender trying to make it allocate lots of memory.
MAX_MESSAGE_BYTES = 64 * 1024
MAX_ACCOUNTS = 100
MAX_NAME_LENGTH = 60
MAX_COUNT = 10_000_000

LENGTH_HEADER = struct.Struct("=I")  # native byte order, unsigned 32-bit


class ProtocolError(Exception):
    """The byte stream is broken; we can no longer trust message framing."""


class InvalidMessage(ValueError):
    """A message arrived intact but its contents are not what we expect."""


@dataclass(frozen=True)
class AccountCount:
    name: str
    new_messages: int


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


def clean_name(raw_name: str) -> str:
    """Make an account name safe and short enough to show in a menu.

    Control and formatting characters (newlines, bidirectional overrides
    and so on) are removed so a strange account name cannot disguise
    itself or break the menu layout.
    """
    visible = []
    for character in raw_name:
        category = unicodedata.category(character)
        if category.startswith("C"):  # Cc, Cf, Cs, Co, Cn
            continue
        visible.append(character)
    name = " ".join("".join(visible).split())  # collapse runs of whitespace
    if len(name) > MAX_NAME_LENGTH:
        name = name[: MAX_NAME_LENGTH - 1] + "\u2026"
    return name or "(unnamed account)"


def _parse_one_account(entry: Any) -> AccountCount:
    if not isinstance(entry, dict):
        raise InvalidMessage("each account must be an object")

    name = entry.get("name")
    new_messages = entry.get("newMessages")
    if not isinstance(name, str):
        raise InvalidMessage("account name must be a string")
    # bool is a subclass of int in Python, so rule it out explicitly.
    if isinstance(new_messages, bool) or not isinstance(new_messages, int):
        raise InvalidMessage("new-message count must be a whole number")
    if new_messages < 0 or new_messages > MAX_COUNT:
        raise InvalidMessage("new-message count is out of range")

    return AccountCount(name=clean_name(name), new_messages=new_messages)


def parse_counts(message: Any) -> tuple[AccountCount, ...]:
    """Validate a 'counts' message and return the per-account counts."""
    if not isinstance(message, dict):
        raise InvalidMessage("message must be an object")
    if message.get("type") != "counts":
        raise InvalidMessage("unknown message type")

    accounts = message.get("accounts")
    if not isinstance(accounts, list):
        raise InvalidMessage("accounts must be a list")
    if len(accounts) > MAX_ACCOUNTS:
        raise InvalidMessage("too many accounts")

    return tuple(_parse_one_account(entry) for entry in accounts)


def total_new(counts: tuple[AccountCount, ...]) -> int:
    return sum(account.new_messages for account in counts)


def has_new_mail(counts: tuple[AccountCount, ...]) -> bool:
    """True when any inbox has new mail; this picks the icon colour."""
    return total_new(counts) > 0


def format_menu_lines(counts: tuple[AccountCount, ...]) -> list[str]:
    """One line per account. Lines are made unique because the menu
    library keys its items by their text."""
    lines: list[str] = []
    for account in counts:
        line = f"{account.name}: {account.new_messages} new"
        candidate = line
        copy_number = 2
        while candidate in lines:
            candidate = f"{line} ({copy_number})"
            copy_number += 1
        lines.append(candidate)
    return lines
