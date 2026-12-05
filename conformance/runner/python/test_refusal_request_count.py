"""A refusal case's ``requestCount: 0`` must see a request that slipped out.

Run: `uv run pytest test_refusal_request_count.py`

Every links.json refusal case queues no mock responses. The runner used to
install its request recorder only when the queue was non-empty, so a refusal
that sent a request first still recorded zero requests and passed.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx

from basecamp.errors import UsageError
import runner
from runner import resolve_link

LINKS = Path(__file__).resolve().parents[2] / "tests" / "links.json"


def _case(name: str) -> dict:
    return next(case for case in json.loads(LINKS.read_text(encoding="utf-8")) if case["name"] == name)


REFUSAL = "Link: a link for another account is refused before sending"


def _run(mapper) -> object:
    return runner.TestRunner(_case(REFUSAL), runner.TestTracker(), mapper).run()


def test_the_refusal_fixture_queues_no_responses():
    case = _case(REFUSAL)
    assert not case.get("mockResponses")
    assert {"type": "requestCount", "expected": 0} in case["assertions"]


def test_a_request_sent_before_the_usage_error_fails_the_case():
    def leaky(operation, **kwargs):
        httpx.delete(kwargs["link"])
        raise UsageError("refused, but only after sending")

    result = _run(leaky)

    assert not result.passed
    assert "Expected 0 requests, got 1" in (result.message or "")


def test_a_refusal_that_sends_nothing_passes():
    def refuses(operation, **kwargs):
        raise UsageError("refused")

    assert _run(refuses).passed


def test_origin_is_resolved_wherever_it_is_written():
    assert resolve_link(" {origin}/999/x", None) == " https://3.basecampapi.com/999/x"
    assert resolve_link("{origin}\\1234/999/x", None) == "https://3.basecampapi.com\\1234/999/x"
    assert resolve_link("https://evil.example.com/999/x", None) == "https://evil.example.com/999/x"
