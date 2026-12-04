"""Bounds contract for the requestCount assertion (#573).

Until this commit the five non-Swift runners evaluated requestCount as a LOWER
bound whenever any mock response carried ``Link: rel="next"``. Every committed
fixture passes under both rules, so nothing in the suite could tell them apart —
the same shape as the #563 delayBetweenRequests regression these support modules
exist to pin. The over-fetch case below is the one that distinguishes them, and
it is the case that matters: pagination.json's maxPages and maxItems fixtures
each queue three pages and assert two requests, so a lower bound green-passes an
SDK that ignored the cap.
"""
from __future__ import annotations

from runner import check_request_count, request_count_applies


def test_exact_count_passes():
    assert check_request_count(2, 2) is None


def test_under_fetch_fails():
    assert check_request_count(1, 2) is not None


def test_over_fetch_fails():
    # The regression. Under the old lower bound this returned None — an SDK
    # that walked all three queued pages instead of stopping at the maxPages
    # cap reported a clean pass.
    assert check_request_count(3, 2) is not None


def test_failure_message_names_both_counts():
    assert check_request_count(3, 2) == "Expected 2 requests, got 3"


def test_zero_requests_is_not_a_free_pass():
    # A test whose operation never reached the wire records zero requests.
    # That must fail an assertion expecting one, not read as "no data, no
    # opinion".
    assert check_request_count(0, 1) is not None


def test_zero_expected_requires_zero_actual():
    assert check_request_count(0, 0) is None
    assert check_request_count(1, 0) is not None


# Applicability contract (#573). The ``link-header`` fixture's requestCount is
# inapplicable to an auto-paginating SDK; its statusCode and noError assertions
# are not. Suppressing the CASE instead of the ASSERTION left the fixture
# executed by nothing at all — it stays in pagination.json and passes
# conformance-fixtures-check and check-fixture-coverage either way, so nothing
# else would have reported it.


def test_request_count_does_not_apply_to_link_header_fixtures():
    assert not request_count_applies(["pagination", "link-header"])


def test_request_count_applies_to_every_other_fixture():
    for tags in ([], ["pagination"], ["retry", "idempotent"]):
        assert request_count_applies(tags)


def test_request_count_applies_to_page_read_fixtures_even_with_link_header():
    # A page sibling never follows Link, so a page-read case's count is exact.
    assert request_count_applies(["pagination", "page-read", "link-header", "continuation"])


def test_link_header_suppression_is_scoped_to_the_count_assertion():
    """The suppression is one assertion wide, not one case wide."""
    tags = ["pagination", "link-header"]
    assertions = [
        {"type": "requestCount", "expected": 1},
        {"type": "statusCode", "expected": 200},
        {"type": "noError"},
    ]
    live = [
        a for a in assertions
        if not (a["type"] == "requestCount" and not request_count_applies(tags))
    ]
    assert [a["type"] for a in live] == ["statusCode", "noError"]
