"""requestBodyRaw and requestHeaderValue, driven through a real case.

Both read what the SDK actually put on the wire: the raw body bytes of an
upload (which the JSON-parsed ``requestBody`` view records as None) and one
header's exact value. Each is proven able to say no as well as yes, by index,
by encoding and for a request the run never made.
"""
from __future__ import annotations

import base64

import pytest

from basecamp import Client, Config
from runner import OperationMapper, _expected_raw_body
from runner import TestRunner as CaseRunner
from runner import TestTracker as Tracker

SGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864"


def run_case(assertions: list[dict]):
    case = {
        "name": "raw body probe",
        "operation": "UploadDirectUpload",
        "method": "PUT",
        "path": "/attachments/direct_uploads/{attachableSgid}.json",
        "pathParams": {"attachableSgid": SGID},
        "requestBody": {"filename": "logo.png", "contentType": "image/png", "data": "hello upload"},
        "mockResponses": [{"status": 204}],
        "assertions": assertions,
    }
    client = Client(config=Config(base_url="https://3.basecampapi.com"), access_token="t")
    try:
        return CaseRunner(case, Tracker(), OperationMapper(client.for_account("999"))).run()
    finally:
        client.close()


def test_raw_body_matches_utf8_and_base64():
    result = run_case(
        [
            {"type": "requestBodyRaw", "expected": "hello upload"},
            {"type": "requestBodyRaw", "index": -1, "expected": base64.b64encode(b"hello upload").decode(), "encoding": "base64"},
        ]
    )
    assert result.passed, result.message


def test_raw_body_mismatch_fails():
    result = run_case([{"type": "requestBodyRaw", "expected": "hello uploaD"}])
    assert not result.passed
    assert "raw request body" in (result.message or "")


def test_raw_body_index_past_the_requests_fails():
    result = run_case([{"type": "requestBodyRaw", "index": 1, "expected": "hello upload"}])
    assert not result.passed
    assert "only 1 requests" in (result.message or "")


def test_header_value_matches_case_insensitively():
    result = run_case([{"type": "requestHeaderValue", "path": "content-TYPE", "expected": "image/png"}])
    assert result.passed, result.message


def test_header_value_mismatch_missing_and_out_of_range_fail():
    for assertion, needle in (
        ({"type": "requestHeaderValue", "path": "Content-Type", "expected": "image/jpeg"}, "got 'image/png'"),
        ({"type": "requestHeaderValue", "path": "X-Absent", "expected": "x"}, "missing"),
        ({"type": "requestHeaderValue", "index": 3, "path": "Content-Type", "expected": "image/png"}, "only 1 requests"),
    ):
        result = run_case([assertion])
        assert not result.passed, assertion
        assert needle in (result.message or ""), result.message


def test_expected_raw_body_decoding():
    assert _expected_raw_body({"expected": "é"}) == "é".encode()
    assert _expected_raw_body({"expected": "AAE=", "encoding": "base64"}) == b"\x00\x01"
    assert _expected_raw_body({"expected": ""}) == b""
    with pytest.raises(ValueError):
        _expected_raw_body({"expected": "not base64!", "encoding": "base64"})
    with pytest.raises(ValueError):
        _expected_raw_body({"expected": "x", "encoding": "latin1"})
