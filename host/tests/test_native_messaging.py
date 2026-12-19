import io
import struct
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from native_messaging import (  # noqa: E402
    MAX_ACCOUNTS,
    MAX_MESSAGE_BYTES,
    MAX_NAME_LENGTH,
    AccountCount,
    InvalidMessage,
    ProtocolError,
    clean_name,
    encode_message,
    format_menu_lines,
    has_new_mail,
    parse_counts,
    read_message,
)


def stream_of(*chunks: bytes) -> io.BytesIO:
    return io.BytesIO(b"".join(chunks))


# --- reading frames -------------------------------------------------------

def test_reads_one_message():
    stream = stream_of(encode_message({"type": "counts", "accounts": []}))
    assert read_message(stream) == {"type": "counts", "accounts": []}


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


# --- validating contents --------------------------------------------------

def test_parses_valid_counts():
    message = {"type": "counts", "accounts": [{"name": "Work", "newMessages": 3}]}
    assert parse_counts(message) == (AccountCount("Work", 3),)


@pytest.mark.parametrize(
    "message",
    [
        [],
        "counts",
        {"type": "other", "accounts": []},
        {"type": "counts"},
        {"type": "counts", "accounts": "nope"},
        {"type": "counts", "accounts": ["nope"]},
        {"type": "counts", "accounts": [{"name": 5, "newMessages": 1}]},
        {"type": "counts", "accounts": [{"name": "A", "newMessages": -1}]},
        {"type": "counts", "accounts": [{"name": "A", "newMessages": 1.5}]},
        {"type": "counts", "accounts": [{"name": "A", "newMessages": "3"}]},
        {"type": "counts", "accounts": [{"name": "A", "newMessages": True}]},
        {"type": "counts", "accounts": [{"name": "A", "newMessages": 10**12}]},
    ],
)
def test_rejects_malformed_messages(message):
    with pytest.raises(InvalidMessage):
        parse_counts(message)


def test_rejects_too_many_accounts():
    accounts = [{"name": "A", "newMessages": 0}] * (MAX_ACCOUNTS + 1)
    with pytest.raises(InvalidMessage):
        parse_counts({"type": "counts", "accounts": accounts})


# --- cleaning names -------------------------------------------------------

def test_clean_name_removes_control_and_bidi_characters():
    assert clean_name("Wo\nrk\u202e\x00") == "Work"


def test_clean_name_collapses_whitespace():
    assert clean_name("  My \t  Mail  ") == "My Mail"


def test_clean_name_truncates_long_names():
    cleaned = clean_name("x" * 500)
    assert len(cleaned) == MAX_NAME_LENGTH
    assert cleaned.endswith("\u2026")


def test_clean_name_never_returns_empty():
    assert clean_name("\n\t") == "(unnamed account)"


# --- formatting -----------------------------------------------------------

def test_has_new_mail_is_false_when_nothing_is_new():
    assert has_new_mail((AccountCount("A", 0), AccountCount("B", 0))) is False
    assert has_new_mail(()) is False


def test_has_new_mail_is_true_when_any_account_has_new_mail():
    assert has_new_mail((AccountCount("A", 0), AccountCount("B", 2))) is True


def test_menu_lines_one_per_account():
    counts = (AccountCount("Work", 2), AccountCount("Home", 0))
    assert format_menu_lines(counts) == ["Work: 2 new", "Home: 0 new"]


def test_menu_lines_are_unique():
    counts = (AccountCount("Gmail", 1), AccountCount("Gmail", 1), AccountCount("Gmail", 1))
    assert format_menu_lines(counts) == ["Gmail: 1 new", "Gmail: 1 new (2)", "Gmail: 1 new (3)"]
