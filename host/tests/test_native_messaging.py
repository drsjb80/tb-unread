import io
import struct
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from native_messaging import (  # noqa: E402
    MAX_LINE_LENGTH,
    MAX_LINES,
    MAX_MESSAGE_BYTES,
    Display,
    InvalidMessage,
    ProtocolError,
    clean_text,
    encode_message,
    make_unique,
    parse_color,
    parse_display,
    read_message,
)


def stream_of(*chunks: bytes) -> io.BytesIO:
    return io.BytesIO(b"".join(chunks))


def display_message(**changes):
    message = {"type": "display", "color": "#34C759", "count": None, "lines": ["Work: 0 new"]}
    message.update(changes)
    return message


# --- reading frames -------------------------------------------------------

def test_reads_one_message():
    stream = stream_of(encode_message({"type": "display"}))
    assert read_message(stream) == {"type": "display"}


def test_reads_messages_in_order_then_none_at_end():
    stream = stream_of(encode_message(1), encode_message(2))
    assert read_message(stream) == 1
    assert read_message(stream) == 2
    assert read_message(stream) is None


def test_empty_stream_means_closed():
    assert read_message(stream_of()) is None


def test_partial_header_is_protocol_error():
    with pytest.raises(ProtocolError):
        read_message(stream_of(b"\x05\x00"))


def test_truncated_body_is_protocol_error():
    frame = encode_message({"a": 1})
    with pytest.raises(ProtocolError):
        read_message(stream_of(frame[:-2]))


def test_oversized_length_is_rejected_before_reading_body():
    header = struct.pack("=I", MAX_MESSAGE_BYTES + 1)
    with pytest.raises(ProtocolError):
        read_message(stream_of(header))


def test_invalid_json_is_protocol_error():
    body = b"{not json"
    with pytest.raises(ProtocolError):
        read_message(stream_of(struct.pack("=I", len(body)), body))


def test_invalid_utf8_is_protocol_error():
    body = b"\xff\xfe"
    with pytest.raises(ProtocolError):
        read_message(stream_of(struct.pack("=I", len(body)), body))


# --- validating display messages -------------------------------------------

def test_parses_icon_only_display():
    display = parse_display(display_message())
    assert display == Display(
        color=(0x34 / 255, 0xC7 / 255, 0x59 / 255), count=None, lines=("Work: 0 new",)
    )


def test_parses_display_with_count():
    assert parse_display(display_message(count=3)).count == 3


@pytest.mark.parametrize(
    "message",
    [
        [],
        "display",
        {"type": "counts", "accounts": []},
        display_message(type="other"),
        display_message(color=None),
        display_message(color="green"),
        display_message(color="#12345"),
        display_message(color="#1234567"),
        display_message(color="#GG0000"),
        display_message(color="#123456; rm -rf /"),
        display_message(count=-1),
        display_message(count=1.5),
        display_message(count="3"),
        display_message(count=True),
        display_message(count=10**12),
        display_message(lines="Work"),
        display_message(lines=[5]),
        display_message(lines=None),
    ],
)
def test_rejects_malformed_messages(message):
    with pytest.raises(InvalidMessage):
        parse_display(message)


def test_rejects_too_many_lines():
    with pytest.raises(InvalidMessage):
        parse_display(display_message(lines=["x"] * (MAX_LINES + 1)))


def test_parse_color_handles_upper_and_lower_case():
    assert parse_color("#ff0000") == (1.0, 0.0, 0.0)
    assert parse_color("#00FF00") == (0.0, 1.0, 0.0)


def test_lines_are_cleaned_and_made_unique():
    display = parse_display(display_message(lines=["Gmail: 1 new", "Gm\nail: 1 new"]))
    assert display.lines == ("Gmail: 1 new", "Gmail: 1 new (2)")


# --- cleaning text --------------------------------------------------------

def test_clean_text_removes_control_and_bidi_characters():
    assert clean_text("Wo\nrk\u202e\x00") == "Work"


def test_clean_text_collapses_whitespace():
    assert clean_text("  My \t  Mail  ") == "My Mail"


def test_clean_text_truncates_long_text():
    cleaned = clean_text("x" * 500)
    assert len(cleaned) == MAX_LINE_LENGTH
    assert cleaned.endswith("\u2026")


def test_clean_text_never_returns_empty():
    assert clean_text("\n\t") == "(blank)"


# --- unique lines ---------------------------------------------------------

def test_make_unique_numbers_repeats():
    assert make_unique(["a", "a", "b", "a"]) == ["a", "a (2)", "b", "a (3)"]
