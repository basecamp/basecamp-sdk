"""requestQueryAbsent, foreignRequestCount and the foreign mock origin (SPEC section 19).

The assertions' failing branches are unreachable from a compliant SDK's
fixture run, and the fixtures that use the foreign origin assert zero or at
most one request to it, so a counter that never moved or a foreign request
that escaped respx would pass them. Both are pinned here.
"""
from __future__ import annotations

import httpx

import runner as conformance_runner
from runner import check_foreign_request_count, check_foreign_request_header_absent, check_request_query_absent

QUERIES = [{}, {"page": ["2"]}, {"page": [""]}]


def test_query_absent_passes():
    assert check_request_query_absent(QUERIES, "page", 0) is None


def test_query_with_a_value_fails():
    assert check_request_query_absent(QUERIES, "page", 1) is not None


def test_query_with_an_empty_value_is_present():
    assert check_request_query_absent(QUERIES, "page", -1) is not None


def test_query_index_past_the_requests_fails():
    assert check_request_query_absent(QUERIES, "page", 3) is not None
    assert check_request_query_absent(QUERIES, "page", -4) is not None
    assert check_request_query_absent([], "page", 0) is not None


def test_foreign_exact_count():
    assert check_foreign_request_count(0, 0, None) is None
    assert check_foreign_request_count(1, 0, None) is not None
    # expected wins over max
    assert check_foreign_request_count(1, 0, 1) is not None


def test_foreign_max():
    assert check_foreign_request_count(1, None, 1) is None
    assert check_foreign_request_count(0, None, 1) is None
    assert check_foreign_request_count(2, None, 1) is not None


def test_foreign_non_integer_expected_fails():
    assert check_foreign_request_count(0, "0", None) is not None
    assert check_foreign_request_count(0, 0.0, None) is not None
    assert check_foreign_request_count(0, False, None) is not None
    assert check_foreign_request_count(0, None, None) is not None


def _case(mock_responses, assertions):
    return {
        "name": "foreign origin wiring",
        "operation": "Probe",
        "mockResponses": mock_responses,
        "assertions": assertions,
    }


def _run(case, fetch):
    tracker = conformance_runner.TestTracker()
    seen = {}

    def mapper(operation, **_kwargs):
        seen.update(fetch(runner))
        return None

    runner = conformance_runner.TestRunner(case, tracker, mapper)
    result = runner.run()
    return runner, tracker, result, seen


def test_foreign_origin_answers_from_the_shared_queue_and_counts():
    case = _case(
        [{"status": 200, "body": [{"id": 1}]}, {"status": 200, "body": [{"id": 2}]}],
        [{"type": "foreignRequestCount", "expected": 1}, {"type": "requestQueryAbsent", "path": "page", "index": -1}],
    )

    def fetch(runner):
        first = httpx.get("https://3.basecampapi.com/a.json?page=2")
        second = httpx.get(f"{runner.foreign_origin}/b.json?page=")
        return {"first": first.json(), "second": second.json()}

    runner, tracker, result, seen = _run(case, fetch)
    assert runner.foreign_origin.startswith("http://127.0.0.1:")
    assert seen == {"first": [{"id": 1}], "second": [{"id": 2}]}
    assert tracker.request_count == 2
    assert runner.foreign_count == 1
    # foreignRequestCount 1 passes; page= on the last (foreign) request fails.
    assert not result.passed
    assert "foreign origin" not in result.message
    assert "'page' absent on request index -1" in result.message


def test_foreign_request_count_fails_when_the_foreign_origin_was_reached():
    case = _case([{"status": 200, "body": []}], [{"type": "foreignRequestCount", "expected": 0}])
    _, _, result, _ = _run(case, lambda runner: {"r": httpx.get(f"{runner.foreign_origin}/x").status_code})
    assert not result.passed
    assert "Expected 0 requests to the foreign origin, got 1" in result.message


def test_a_redirect_to_the_foreign_origin_is_served_from_the_same_queue():
    case = _case(
        [{"status": 302, "headers": {"Location": "{{foreignOrigin}}/moved.json"}}, {"status": 200, "body": [{"id": 3}]}],
        [{"type": "foreignRequestCount", "max": 1}],
    )

    def fetch(runner):
        response = httpx.get("https://3.basecampapi.com/start.json", follow_redirects=True)
        return {"body": response.json(), "url": str(response.url)}

    runner, tracker, result, seen = _run(case, fetch)
    assert result.passed, result.message
    assert seen == {"body": [{"id": 3}], "url": f"{runner.foreign_origin}/moved.json"}
    assert tracker.request_count == 2
    assert runner.foreign_count == 1


def test_an_unresolved_header_token_fails_the_case_before_dispatch():
    # Raised while serving, the resolver's error would reach the SDK as a
    # transport error, and errorRaised would take it for the SDK's own.
    case = _case(
        [{"status": 200, "headers": {"Link": '<{{foreignOrign}}/projects.json?page=2>; rel="next"'}, "body": []}],
        [{"type": "errorRaised"}],
    )
    dispatched = []

    def fetch(runner):
        dispatched.append(True)
        raise RuntimeError("the SDK failed")

    _, _, result, _ = _run(case, fetch)
    assert dispatched == []
    assert not result.passed
    assert "fixture error: mockResponses[0].headers.Link" in result.message


def test_an_unknown_assertion_type_fails():
    case = _case([{"status": 200, "body": []}], [{"type": "noSuchAssertion"}])
    _, _, result, _ = _run(case, lambda runner: {})
    assert not result.passed
    assert "Unknown assertion type: noSuchAssertion" in result.message


def test_foreign_request_header_absent_holds_with_no_foreign_request():
    assert check_foreign_request_header_absent([], "Authorization") is None


def test_foreign_request_header_absent_names_the_request_case_insensitively():
    foreign = [{"accept": "*/*"}, {"x-api-key": ""}]
    assert check_foreign_request_header_absent(foreign, "Authorization") is None
    message = check_foreign_request_header_absent(foreign, "X-Api-Key")
    assert message is not None and "foreign request 1" in message


def test_the_foreign_origin_records_the_headers_it_received():
    case = _case(
        [{"status": 200, "body": []}],
        [{"type": "foreignRequestCount", "expected": 1}, {"type": "foreignRequestHeaderAbsent", "path": "Cookie"}],
    )

    def fetch(runner):
        return {"r": httpx.get(f"{runner.foreign_origin}/x", headers={"Cookie": "a=b"}).status_code}

    runner, _, result, _ = _run(case, fetch)
    assert runner.foreign_headers[0]["cookie"] == "a=b"
    assert not result.passed
    assert "Expected no request to the foreign origin to carry Cookie, but foreign request 0 did" in result.message
