"""requestHeaderSame (SPEC section 19): one header on two requests, exactly once each, equal or not."""

from __future__ import annotations

import pytest

from runner import check_request_header_same, request_options_for

KEY = "Idempotency-Key"


def sent(*values: str) -> dict[str, list[str]]:
    return {"idempotency-key": list(values)} if values else {}


@pytest.mark.parametrize(
    ("first", "second", "expected"),
    [
        (sent('"a"'), sent('"a"'), True),
        (sent('"a"'), sent('"b"'), False),
    ],
)
def test_holds(first, second, expected):
    assert check_request_header_same(first, second, KEY, 1, 2, expected) is None


@pytest.mark.parametrize(
    ("first", "second", "expected", "needle"),
    [
        (sent('"a"'), sent('"b"'), True, "to be equal"),
        (sent('"a"'), sent('"a"'), False, "to be different"),
        (sent(), sent('"a"'), True, "exactly once on request index 1"),
        (sent('"a"'), sent(), False, "exactly once on request index 2"),
        (sent('"a"', '"a"'), sent('"a"'), True, "sent 2 times"),
        (None, sent('"a"'), True, "index 1, but that request was not recorded"),
        (sent('"a"'), None, True, "index 2, but that request was not recorded"),
    ],
)
def test_fails(first, second, expected, needle):
    failure = check_request_header_same(first, second, KEY, 1, 2, expected)
    assert failure is not None and needle in failure, failure


def test_the_header_name_is_matched_case_insensitively():
    assert check_request_header_same(sent('"a"'), sent('"a"'), "IDEMPOTENCY-KEY", 0, 1, True) is None


def test_request_options_carry_the_freshness_mode():
    assert request_options_for({"freshness": "require"}).freshness == "require"
    assert request_options_for({"headers": {KEY: '"k"'}}).freshness == "automatic"
