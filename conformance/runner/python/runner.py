#!/usr/bin/env python3
"""Conformance test runner for the Python SDK.

Reads JSON test definitions from conformance/tests/ and executes
them against the SDK using respx for HTTP stubbing.
"""

from __future__ import annotations

import base64
import binascii
import datetime
import json
import math
import os
import re
import sys
import time
from email.utils import formatdate
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, parse_qsl, urlparse

import httpx
import respx

import basecamp
from basecamp import (
    BookmarkLink,
    BubbleUpLink,
    Client,
    Config,
    StaticTokenProvider,
    SubscriptionLink,
    TodoCompletionLink,
    UnreadLink,
)
from basecamp.services.filing_wait import (
    FilingFailedError,
    FilingMayHaveStartedError,
    FilingRefusedError,
    FilingUnsettledError,
)
from basecamp.auth import BearerAuth
from basecamp.errors import (
    BasecampError,
    ErrorCode,
    BucketMismatchError,
    NotConfirmedError,
    OutcomeUnknownError,
    CampfireDiscoveryIncompleteError,
    NoRecordingTypeError,
    RecordingUnresolvedError,
    UnknownRecordingTypeError,
)

# Wire keys for todo write operations; identical to the Python kwarg /
# edit-attribute names, so fixtures map onto the SDK surface directly.
_TODO_WRITE_FIELDS = (
    "content",
    "description",
    "assignee_ids",
    "completion_subscriber_ids",
    "due_on",
    "starts_on",
    "notify",
    "repetition_schedule_attributes",
)
# The todolist writable set is exactly this pair, and it is the same pair for a
# todolist group — the composite is deliberately variant-agnostic, so nothing
# downstream branches on which shape came back from the GET.
_TODOLIST_WRITE_FIELDS = ("name", "description", "track_todolist")
_DOCUMENT_WRITE_FIELDS = ("title", "content")
_SCHEDULE_ENTRY_WRITE_FIELDS = (
    "summary",
    "starts_at",
    "ends_at",
    "description",
    "all_day",
    "participant_ids",
    "notify",
    "url",
    "highlighted",
)
# Create takes `status` too — it is a Recording column, so BC3 reads it outside
# the schedule_entry envelope and it is not a ReplaceScheduleEntry member.
_SCHEDULE_ENTRY_CREATE_FIELDS = _SCHEDULE_ENTRY_WRITE_FIELDS + ("status",)
_CARD_WRITE_FIELDS = ("title", "content", "due_on", "assignee_ids", "notify")

# Sentinel distinguishing "key absent from the JSON body" from a present None.
_MISSING = object()


# =============================================================================
# Case census (#602)
# =============================================================================
#
# Every non-live fixture case must be accounted for by the run::
#
#     passed + failed + skipped  ==  cases in conformance/tests/**/*.json
#                                    whose mode != "live"
#
# The left side is what the runner actually did. The right side is counted by
# ``count_non_live_cases`` below — a SEPARATE walk and parse, deliberately not
# the runner's own load path. That independence is the entire point: a check fed
# by the load path can only confirm the load path agrees with itself.
#
# Why ``mode != "live"`` rather than ``mode == "mock"``: all six runners select
# with "mock unless told otherwise" (``is_mock_mode`` here, and its five
# equivalents), so a typo'd ``mode: "moc"`` is dropped by every runner at once
# with nothing printed anywhere. Counting the expected side as "not explicitly
# live" turns that silent divergence into arithmetic.
#
# Catches: an unrecognized ``mode``; a fixture that failed to parse or was never
# globbed (including one nested below ``conformance/tests/``, which no runner
# discovers — hence the recursive walk); a case dropped between load and
# dispatch; a fixture emptied to ``[]`` (which the census REFUSES rather than
# counts — see ``count_non_live_cases``, and note that counting it would make
# this bullet a lie); and any future skip channel that bypasses the counters,
# because the counters are what it reads.
#
# The typo is not this check's alone to catch, and saying so is what keeps the
# rest of the list honest: ``make conformance-fixtures-check`` validates
# ``conformance/tests/*.json`` against ``conformance/schema.json``, whose
# ``mode`` is ``enum: ["mock", "live"]``, so a typo in a TOP-LEVEL fixture fails
# there first and this census is defense in depth for that one case. What that
# gate structurally cannot see is everything else above — its glob is not
# recursive, so a fixture nested below ``conformance/tests/`` is validated by
# nothing AND run by nothing (verified: such a file passes the schema gate and
# fails this census); a fixture truncated to ``[]`` is a valid array of zero
# cases; and a case dropped between load and dispatch is not a fixture-format
# question at all. Nor does that gate run when ``make conformance-<lang>`` is
# invoked alone.
#
# Does NOT catch the all-six case #602 names — one case every runner excludes
# for its own reason, which leaves each runner's own census green. That needs
# the six exclusion sets in one place, hence artifact plumbing across six CI
# jobs; #602 stays open for it.


def is_mock_mode(mode: str | None) -> bool:
    """Whether a fixture case's ``mode`` selects this runner.

    Absent means mock: live cases are TS-only (the canonical wire-capturer), and
    every other value is nobody's. Shared with the census self-tests so the rule
    the run loop applies is the rule under test, not a copy of it.

    Defaults on ``None`` ONLY, not on falsiness. ``(mode or "mock")`` reads
    ``"mode": ""`` as an absent key and runs it, where the four null-coalescing
    runners refuse it — and since the census counts ``""`` as non-live either
    way, the divergence this check exists to expose would have stayed green here.
    """
    return (mode if mode is not None else "mock") == "mock"


def _fixture_files(tests_dir: str | Path) -> list[Path]:
    """Every ``*.json`` under ``tests_dir``, recursively, sorted by path.

    ``os.walk`` with ``onerror``, NOT ``Path.rglob``: rglob suppresses the
    ``OSError`` raised while scanning, so an unreadable subdirectory is simply
    omitted. The runner's non-recursive glob omits it too, so its cases leave
    both sides of the census at once and the totals still agree — a fail-closed
    walk failing open, which is the one failure this function must not have.
    """

    def onerror(err: OSError) -> None:
        raise RuntimeError(f"could not walk {getattr(err, 'filename', tests_dir)}: {err}")

    files: list[Path] = []
    for root, _dirs, names in os.walk(tests_dir, onerror=onerror):
        files.extend(Path(root) / name for name in names if name.endswith(".json"))
    return sorted(files)


def _conformance_code(error: BaseException) -> object:
    """The errorCode a fixture asserts for ``error``.

    ``NotConfirmedError`` maps to ``not_confirmed`` and ``OutcomeUnknownError``
    to ``outcome_unknown`` by their classes (conformance/schema.json,
    requestOptions.freshness; SPEC section 13 "The outcome-unknown error"):
    Python's ErrorCode is a closed StrEnum, so the SDK's ``code`` for each
    stays ``api_error``. Every other error is asserted by its own ``code``.
    """
    if isinstance(error, NotConfirmedError):
        return "not_confirmed"
    if isinstance(error, OutcomeUnknownError):
        return "outcome_unknown"
    return getattr(error, "code", None)


def count_non_live_cases(tests_dir: str | Path) -> int:
    """Count fixture cases whose mode is not ``"live"``, recursively.

    Fail-closed in four places, each a way the count could certify nothing while
    looking green: an unreadable tree, a fixture that does not parse, a fixture
    emptied to ``[]``, and a walk that found no fixture files at all.
    """
    files = _fixture_files(tests_dir)
    if not files:
        raise RuntimeError(f"no *.json fixture files found under {tests_dir}")

    cases = 0
    for file in files:
        try:
            # UTF-8 regardless of process locale (LC_ALL=C would otherwise read
            # as US-ASCII whenever UTF-8 mode is off)
            parsed = json.loads(file.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, OSError) as e:
            raise RuntimeError(f"{file}: {e}") from e
        if not isinstance(parsed, list):
            raise RuntimeError(f"{file}: fixture is not a JSON array")
        # An emptied fixture is REFUSED, not counted as zero, and this is the
        # one rejection that carries the whole-file guarantee. It is the single
        # truncation both sides of the census read identically: the runner
        # registers nothing from the file and the census expects nothing, so the
        # two totals fall together and no mismatch ever appears. Counting it
        # would make "a fixture truncated to []" a claim this check cannot keep.
        # A file declaring no cases tests nothing, so refusing it costs nothing
        # — and it closes the same hole in conformance-fixtures-check, where an
        # empty array is a schema-valid list of zero items.
        if not parsed:
            raise RuntimeError(f"{file}: fixture declares no cases; delete the file or restore its cases")
        # Only ``mode`` is read: the census must survive a fixture whose other
        # fields this runner cannot model, or it would report a failure for a
        # case the run itself handled fine.
        cases += sum(1 for case in parsed if not isinstance(case, dict) or case.get("mode") != "live")
    return cases


def write_execution_manifest(runner: str, total: int, executed: int, excluded: list[tuple[str, str, str]]) -> None:
    """Write one runner's exclusion set for the cross-runner gate (#602).

    The case census answers "did THIS runner account for every case". A case
    every runner excludes leaves all six censuses green, because each counted
    its own skip — only scripts/check-fixture-execution.rb, comparing these
    manifests, can see it.

    ``executed`` is recorded alongside the exclusions and asserted against the
    census total: without it, a case a runner silently dropped is simply absent
    from the exclusion set, and "absent" reads identically to "ran fine".

    Sorted, so a re-run is byte-identical.
    """
    if executed + len(excluded) != total:
        raise RuntimeError(
            f"manifest for {runner} is internally inconsistent: {executed} executed + "
            f"{len(excluded)} excluded != {total} non-live cases; the run dropped a case "
            "without recording it as either"
        )

    path = Path(__file__).resolve().parents[3] / "conformance" / "manifests"
    path.mkdir(parents=True, exist_ok=True)
    body = {
        "runner": runner,
        "total_non_live": total,
        "executed": executed,
        "excluded": [{"file": f, "name": n, "reason": r} for f, n, r in sorted(excluded)],
    }
    # `ensure_ascii=True` is json.dumps' default and it is load-bearing here, not
    # incidental: `excluded` carries case names straight from the fixtures, and
    # write_text() with no encoding= encodes in the locale's. The conformance
    # step runs under LC_ALL=C PYTHONUTF8=0, so the moment someone passes
    # ensure_ascii=False for prettier manifests this line raises
    # UnicodeEncodeError on the first case name with an em dash. Pass an
    # encoding= here if that day comes; do not just flip the flag.
    (path / f"{runner}.json").write_text(json.dumps(body, indent=2) + "\n")


def case_count_failure(ran: int, expected: int) -> str | None:
    """Compare what the run accounted for against the census; None when equal."""
    if ran == expected:
        return None
    if ran < expected:
        return (
            f"case census: the run accounted for {ran} case(s) (passed+failed+skipped) "
            f"but conformance/tests holds {expected} non-live case(s) — "
            f"{expected - ran} executed by nothing. An unrecognized `mode`, a fixture "
            "that failed to parse or was never globbed, or a case dropped between load "
            "and dispatch will do this."
        )
    return (
        f"case census: the run accounted for {ran} case(s) (passed+failed+skipped) "
        f"but conformance/tests holds only {expected} non-live case(s) — "
        f"{ran - expected} more than the fixtures declare."
    )


def error_raised_failure(dispatch_failed: bool) -> str | None:
    """Validate one ``errorRaised`` assertion; None when it holds.

    The inverse of noError, and deliberately code-agnostic. The
    malformed-response family (#576) is refused by a hand-written guard in
    TypeScript, Python and Ruby and by the model decoder in Go, Kotlin and
    Swift; those two mechanisms share no canonical error code, so pinning
    errorType would make the fixture unwritable. What all six agree on is that
    the call fails at all — which, paired with requestCount, is the whole
    contract: the composite refused the field instead of writing it.

    Split out of the assertion loop so the failing branch is unit-testable. NO
    COMMITTED FIXTURE CAN REACH IT: every case declaring errorRaised is one the
    SDK does refuse, so a handler that accepted everything would report green in
    all six runners at once. That is the #563 shape — a delayBetweenRequests
    check that passed vacuously because no fixture supplied a gap it could fail
    on — and the reason ``make conformance-runner-tests`` exists.

    The message is pinned verbatim by the unit tests in all six runners: a
    fixture debugged in one language should not read differently in another.
    """
    return None if dispatch_failed else "Expected the call to fail, but it succeeded"


def check_delay_gaps(delays: list[float], min_delay: float | None, index: int | None, request_count: int) -> str | None:
    """Validate one ``delayBetweenRequests`` assertion; None when it holds.

    ``delays`` is the list of inter-request gaps, so N requests yield N-1
    entries and gap i is the interval between request i and request i+1.
    The contract in conformance/schema.json:

    * A NAMED index selects exactly that gap, bounds-checked unconditionally.
      A gap the run never produced is a failure, not a silent pass — the whole
      point of a timing pin is to catch a dropped backoff, and a dropped
      backoff is precisely what removes the gap.
    * An OMITTED index requires the minimum on EVERY gap. Zero gaps means
      nothing was measured, so that fails too: an "every gap" rule with no
      gaps left would otherwise wave through a run that dropped every retry.
    * Negative indexes are rejected rather than wrapping to the end the way
      the per-request assertions do. There is no sensible "last gap" when the
      point of naming one is to pin a specific backoff.

    An absent or zero ``min_delay`` still asserts that the gap EXISTS. The
    default is applied HERE rather than at the call site so a truthiness gate
    (``if min_delay:``, which discards a legitimate ``min: 0``) cannot quietly
    reduce the assertion to nothing — the false-green class this exists to kill.

    ``request_count`` is passed rather than inferred as ``len(delays) + 1``:
    that inference assumes at least one request, so a run that failed before
    dispatching anything would report "only 1 request(s) were made".
    """
    min_delay = 0 if min_delay is None else min_delay

    if index is not None:
        if index < 0:
            return f"delayBetweenRequests gap index must be non-negative, got {index}"
        if index >= len(delays):
            return f"Expected a delay at gap {index}, but only {request_count} request(s) were made"
        if delays[index] < min_delay:
            return f"Expected minimum delay of {min_delay}ms at gap {index}, got {delays[index]}ms"
        return None

    if not delays:
        return f"Expected a delay between requests, but only {request_count} request(s) were made"
    for i, delay in enumerate(delays):
        if delay < min_delay:
            return f"Expected minimum delay of {min_delay}ms at gap {i}, got {delay}ms"
    return None


def check_request_count(actual: int, expected: int) -> str | None:
    """Validate one ``requestCount`` assertion; None when it holds.

    EXACT, always — including the auto-paginating fixtures. The runner used to
    relax this to a lower bound whenever any mock response carried
    ``Link: rel="next"``, on the theory that an auto-paginating SDK would
    legitimately make more requests than the fixture named. That is backwards
    for the fixtures the relaxation covered: in conformance/tests/pagination.json,
    "Pagination stops at maxPages safety cap" and "maxItems caps results across
    pages" each queue THREE pages and expect TWO requests, because stopping
    early is the behavior under test. ``>=`` passes an SDK that ignored the cap
    and walked every page. "Auto-pagination follows Link headers across multiple
    pages" is the exposed case: its only assertions are requestCount and
    noError, so an over-fetch has nothing else to catch it.

    The one fixture where the count genuinely does not apply to an
    auto-paginating SDK — "List operation returns first page with Link header",
    which asserts a single request — carries the ``link-header`` tag, and
    ``request_count_applies`` reports False for it. Nothing that still reaches
    this function needs the relaxation.

    Swift took this in #558; #573 is the same fix for the other five runners.
    """
    if actual != expected:
        return f"Expected {expected} requests, got {actual}"
    return None


#: Marks a fixture whose requestCount counts first-page requests only, which an
#: auto-paginating SDK cannot satisfy.
LINK_HEADER_TAG = "link-header"

#: Marks a single-page read case, whose requestCount always applies.
PAGE_READ_TAG = "page-read"


def request_count_applies(tags: list[str]) -> bool:
    """Whether a fixture's ``requestCount`` assertion is meaningful for this SDK.

    SCOPE: this suppresses ONE ASSERTION, not the whole test case. An earlier
    revision skipped the entire ``link-header`` case in every runner, which took
    its ``statusCode: 200`` and ``noError`` assertions down with the
    inapplicable ``requestCount`` — Kotlin and Swift had always skipped the case
    wholesale, so once Go, Python, Ruby and TypeScript joined them the fixture
    was executed by nothing at all while still sitting in
    conformance/tests/pagination.json, passing conformance-fixtures-check and
    check-fixture-coverage. That is the #572 shape ("present, run by nothing")
    one layer down. Only the count is inapplicable; the status code and the
    absence of an error are not, and they are the assertions that catch an
    auto-paginating SDK that walked the Link header into an error.

    A ``page-read`` case is the exception: a page sibling sends exactly one
    request per call and never follows ``Link``, so its count is exactly what
    the case says, ``link-header`` tag or not (SPEC section 8, Single-Page Reads).
    """
    return PAGE_READ_TAG in tags or LINK_HEADER_TAG not in tags


def check_url_origin(tags: list[str] | None, expected: str, request_count: int, raised: bool) -> str | None:
    """Validate one ``urlOrigin`` assertion: None when it holds, else a message.

    "rejected" always means the foreign link was not followed: one request.
    For a walk that is the whole contract. A page read (SPEC §8 "Single-Page
    Reads", step 5) owes more: it must RAISE when the next link is off the
    request's origin, since the continuation it would otherwise return is the
    foreign URL itself. One request alone cannot tell that sibling from a correct
    one, so a page-read case also requires that the operation raised (any error;
    the fixture does not pin which).
    """
    if expected != "rejected":
        return None
    if request_count > 1:
        return f"Expected cross-origin URL rejection (1 request), but {request_count} requests were made"
    if PAGE_READ_TAG in (tags or []) and not raised:
        return "Expected the page read to raise on a cross-origin next link (SPEC §8 Single-Page Reads), but it returned without an error"
    return None


@dataclass
class TestTracker:
    requests: list[dict] = field(default_factory=list)

    def record_request(
        self,
        *,
        monotonic_time: float,
        method: str,
        url: str,
        headers: dict,
        body: Any = None,
        raw_body: bytes = b"",
        header_values: dict[str, list[str]] | None = None,
    ) -> None:
        # raw_body: the bytes the request carried (requestBodyRaw);
        # header_values: every value of each header, keyed lowercase, so
        # requestHeaderValue can fail a repeated header (SPEC §19) where the
        # joined `headers` view cannot count it.
        self.requests.append(
            {
                "monotonic_time": monotonic_time,
                "method": method,
                "url": url,
                "headers": headers,
                "body": body,
                "raw_body": raw_body,
                "header_values": header_values or {},
            }
        )

    def reset(self) -> None:
        self.requests.clear()

    @property
    def request_count(self) -> int:
        return len(self.requests)

    @property
    def delays_between_requests(self) -> list[int]:
        # Elapsed ms between consecutive requests, from monotonic captures.
        # Wall-clock (time.time) can step or slew mid-test and read a sleep
        # as shorter than it was — the delay-flake class from #496. Monotonic
        # deltas mirror the Go runner's time.Time subtraction.
        if len(self.requests) < 2:
            return []
        return [
            int((b["monotonic_time"] - a["monotonic_time"]) * 1000) for a, b in zip(self.requests, self.requests[1:])
        ]


# SPEC section 13, Per-Call Request Options. The key under which this runner
# passes a fixture's requestOptions.probe as an opaque value. A module-level
# object: the runner owns it, so no other code can name it, and the SDK has no
# way to read a value it cannot name.
PROBE_KEY = object()

# The operations whose dispatch below forwards request options. A case carrying
# requestOptions for any other operation fails instead of silently running with
# the options dropped.
REQUEST_OPTIONS_OPERATIONS = frozenset(
    {
        "ListProjects",
        "GetProject",
        "CreateProject",
        "TrashProject",
        "UpdateTodo",
        "EditTodo",
        "CreateTodo",
        "UploadDirectUpload",
        # Link siblings (SPEC section 24) take request options like every generated operation.
        "GetBookmarkByLink",
        "BookmarkReadableByLink",
        "DeleteBookmarkByLink",
        "CreateBubbleUpByLink",
        "MarkReadableReadByLink",
        "UnsubscribeByLink",
        "CompleteTodoByLink",
    }
)


class ProbeTransport(httpx.BaseTransport):
    """The probe at this runner's transport seam, standing in for an app's.

    Reads the runner's own value from the call's RequestOptions, which the SDK
    hands over unread in the request's extensions, and reflects it into
    X-Conformance-Probe. A headerInjected assertion on that header at each index
    is the proof the value reached the transport on that request; the SDK itself
    never puts it on the wire. Delegates to httpx's own transport, which respx
    intercepts exactly as it does for a client built without one.
    """

    def __init__(self) -> None:
        self._inner = httpx.HTTPTransport()

    def handle_request(self, request: httpx.Request) -> httpx.Response:
        options = request.extensions.get(basecamp.REQUEST_OPTIONS_EXTENSION)
        if options is not None and PROBE_KEY in options.values:
            request.headers["X-Conformance-Probe"] = options.values[PROBE_KEY]
        return self._inner.handle_request(request)

    def close(self) -> None:
        self._inner.close()


def request_options_for(spec: dict | None) -> basecamp.RequestOptions | None:
    """A fixture's requestOptions as the SDK's RequestOptions (None when absent).

    Constructed inside the case's try: an owned or malformed header is a usage
    error raised here, before any request, and is the case's error.
    """
    if spec is None:
        return None
    values = {PROBE_KEY: spec["probe"]} if "probe" in spec else None
    # freshness (SPEC section 13 "Read-Your-Writes Tokens") is the SDK's own
    # key, the fixture's value passed as the Python mode string.
    return basecamp.RequestOptions(
        headers=spec.get("headers"), values=values, freshness=spec.get("freshness", "automatic")
    )


def check_request_header_same(
    first: dict[str, list[str]] | None,
    second: dict[str, list[str]] | None,
    name: str,
    index: int,
    other_index: int,
    expected: bool,
) -> str | None:
    """Validate one ``requestHeaderSame`` assertion (SPEC section 19); None when it holds.

    ``first`` and ``second`` are the two requests' header values keyed
    lowercase (None when that request was never made). The header must be on
    each exactly once, and ``expected`` says whether the two values are equal.
    """
    for idx, values in ((index, first), (other_index, second)):
        if values is None:
            return f"Expected header {name} on request index {idx}, but that request was not recorded"
        sent = values.get(name.lower(), [])
        if len(sent) != 1:
            return f"Expected header {name} exactly once on request index {idx}, but it was sent {len(sent)} times"
    a = first[name.lower()][0]  # type: ignore[index]
    b = second[name.lower()][0]  # type: ignore[index]
    if (a == b) != expected:
        relation = "equal" if expected else "different"
        return f"Expected header {name} on request indexes {index} and {other_index} to be {relation}, got {a!r} and {b!r}"
    return None


class ErrorMapper:
    """Used when client construction itself fails."""

    def __init__(self, error: Exception):
        self._error = error

    def __call__(self, *args: Any, **kwargs: Any) -> Any:
        raise self._error


# The date window every GetUpcomingSchedule case is dispatched with. Fixed in
# the runner rather than read from the case: the cases predate the
# requestQueryParam assertion, which could now pin it.
UPCOMING_WINDOW_START = "2026-06-01"
UPCOMING_WINDOW_END = "2026-06-30"


# attachable_sgid is passed explicitly by the dispatch (it is required), so it
# is deliberately absent here — this list is only the presence-bearing members,
# where "sent as empty" and "not sent" are different writes.
_UPLOAD_VERSION_WRITE_FIELDS = ("base_name", "description", "notify", "subscriptions")


def _summarize_upcoming_merged(merged: dict) -> dict:
    """Flatten the merged upcoming schedule into top-level scalars.

    Read back through what the composite returned (Python's model is the
    decoded dict). `order` is each merged entry as "<id>/<comments_count>":
    occurrences of one entry share an id, and comments_count is unique per
    element in the fixtures, so it tells two occurrences apart.
    """
    entries = merged["schedule_entries"]
    assignables = merged["assignables"]
    return {
        "schedule_entries_count": len(entries),
        "order": ",".join(f"{e['id']}/{e['comments_count']}" for e in entries),
        "assignables_count": len(assignables),
        "assignable_ids": ",".join(str(a["id"]) for a in assignables),
    }


def _summarize_upload_versions(versions: list) -> dict:
    """Flatten the versions array into top-level scalars.

    GET /uploads/{id}/versions.json returns an ARRAY, and a responseBody path
    resolves as a top-level key only, so the assertions cannot walk into it.
    Same shape as _summarize_upcoming, for the same reason.
    """
    summary: dict[str, Any] = {
        "versions_count": len(versions),
        "current_count": sum(1 for v in versions if (v.get("upload") or {}).get("current")),
    }
    if versions:
        first = versions[0]
        first_upload = first.get("upload") or {}
        summary["first_action"] = first["action"]
        summary["first_filename"] = first_upload.get("filename")
        summary["first_content_type"] = first_upload.get("content_type")
        summary["first_byte_size"] = first_upload.get("byte_size")
        summary["first_current"] = first_upload.get("current")

        last = versions[-1]
        summary["last_action"] = last["action"]
        # A version whose recordable no longer resolves omits the upload object
        # entirely — the optionality UploadVersion.upload declares.
        summary["last_has_upload"] = last.get("upload") is not None
    return summary


def _summarize_upcoming(envelope: dict) -> dict:
    """Flatten the upcoming-schedule envelope into top-level scalars.

    Go and TypeScript resolve a responseBody path as a top-level key only, so
    the assertions have to read scalars rather than walk into the arrays. Python
    is lenient — `upcoming` hands back the parsed body verbatim — so this reads
    the wire keys directly; the strict tiers (Swift, Kotlin) build the same
    summary out of decoded models, which is where the contract is enforced.
    """
    entries = envelope["schedule_entries"]
    occurrences = envelope["recurring_schedule_entry_occurrences"]
    assignables = envelope["assignables"]

    summary: dict[str, Any] = {
        "schedule_entries_count": len(entries),
        "recurring_occurrences_count": len(occurrences),
        "assignables_count": len(assignables),
    }
    if entries:
        summary["entry_summary"] = entries[0]["summary"]
        summary["entry_recurring"] = entries[0]["recurring"]
        summary["entry_bucket_name"] = entries[0]["bucket"]["name"]
        summary["entry_starts_at_form"] = (
            "date-time"
            if isinstance(basecamp.parse_flexible_time(entries[0]["starts_at"]), datetime.datetime)
            else "date"
        )
    if occurrences:
        summary["occurrence_recurring"] = occurrences[0]["recurring"]
        summary["occurrence_all_day"] = occurrences[0]["all_day"]
        summary["occurrence_starts_at"] = occurrences[0]["starts_at"]
        summary["occurrence_starts_at_form"] = (
            "date-time"
            if isinstance(basecamp.parse_flexible_time(occurrences[0]["starts_at"]), datetime.datetime)
            else "date"
        )
    if assignables:
        summary["assignable_content"] = assignables[0]["content"]
        summary["assignable_type"] = assignables[0]["type"]
        summary["assignable_parent_title"] = assignables[0]["parent"]["title"]
        summary["assignable_completion_url"] = assignables[0]["completion_url"]
    return summary


_HEADER_TOKEN = re.compile(r"^\{\{(.*)\}\}$")
_HTTPDATE_TOKEN = re.compile(r"^httpdate\+([0-9]{1,9})s$")
_FOREIGN_ORIGIN_TOKEN = "{{foreignOrigin}}"
_ANY_TOKEN = re.compile(r"\{\{\S*")

#: The runner's second mock origin, which `{{foreignOrigin}}` resolves to. An
#: http localhost origin, so the SDK's HTTPS rule never refuses it before the
#: origin check under test does; the second candidate covers a case whose
#: baseUrl happens to be the first.
FOREIGN_ORIGIN_CANDIDATES = ("http://127.0.0.1:9877", "http://127.0.0.1:9878")


def foreign_origin_for(origin: str) -> str:
    """The second mock origin for a client on `origin`."""
    return next(c for c in FOREIGN_ORIGIN_CANDIDATES if c != origin)


def resolve_header_value(value: str, now: float, foreign_origin: str) -> str:
    """Substitute the tokens a fixture header value may carry, `{{httpdate+Ns}}` and `{{foreignOrigin}}`.

    `{{foreignOrigin}}` may sit anywhere in a value (a Link target or a
    Location) and is replaced by the runner's second mock origin before
    anything else. Any other `{{`, closed or not, left anywhere in the value is an error
    too, not only a whole one: a typo'd `<{{foreignOrign}}/projects.json?page=3>`
    served literally resolves as a same-origin path, and a case counting
    foreign requests then passes having never named the foreign origin.

    Resolved at the moment the response is served (SPEC section 19,
    conformance/schema.json) to the IMF-fixdate of floor(now) + N + 1 seconds:
    the first whole second strictly more than N seconds after the second the
    response is served in. A compliant SPEC section 6 parser sees a remainder in
    (N - latency, N + 1] and, rounding up, computes at least N whole seconds, so
    the fixture pairs it with a `delayBetweenRequests` floor of N * 1000 ms. It
    exists because a static fixture has no clock: a literal past date pins only
    the fall-through, and a far-future one is differently behaved per host.

    N is one to nine digits, so the arithmetic is exact everywhere and every
    runner's date formatter stays in range; a longer N is an unrecognised token.

    An unrecognised `{{...}}` is an error rather than a literal: a typo'd token
    served verbatim would be an unparseable header, which the SDK answers with
    its ordinary backoff -- the exact outcome the case exists to distinguish from.
    Every other value passes through untouched.
    """
    value = value.replace(_FOREIGN_ORIGIN_TOKEN, foreign_origin)
    token = _HEADER_TOKEN.match(value)
    if token is None:
        stray = _ANY_TOKEN.search(value)
        if stray is not None:
            raise ValueError(
                f"unrecognised header token {stray.group(0)!r} in {value!r}: only a whole-value {{{{httpdate+Ns}}}} and {{{{foreignOrigin}}}} anywhere are defined (conformance/schema.json)"
            )
        return value
    inner = _HTTPDATE_TOKEN.match(token.group(1))
    if inner is None:
        raise ValueError(
            f"unrecognised header token {value!r}: only {{{{httpdate+Ns}}}} and {{{{foreignOrigin}}}} are defined (conformance/schema.json)"
        )
    return formatdate(math.floor(now) + int(inner.group(1)) + 1, usegmt=True)


def check_request_query_absent(queries: list[dict[str, list[str]]], name: str, index: int) -> str | None:
    """requestQueryAbsent (SPEC section 19): the request at ``index`` (0-based;
    negative counts from the end) carries no query parameter named ``name``.

    ``queries`` are parsed with blank values kept, so ``page=`` is present and
    fails. An index past the recorded requests fails rather than passing
    vacuously. Returns None when it holds and a failure message otherwise.
    """
    i = index + len(queries) if index < 0 else index
    if i < 0 or i >= len(queries):
        return f"Expected query parameter {name!r} absent on request index {index}, but only {len(queries)} requests were recorded"
    if name in queries[i]:
        return f"Expected query parameter {name!r} absent on request index {index}, got {queries[i][name]!r}"
    return None


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def check_foreign_request_count(count: int, expected: Any, max_count: Any) -> str | None:
    """foreignRequestCount (SPEC section 19): the runner's second mock origin
    received exactly ``expected`` requests or, with no ``expected``, at most
    ``max_count``. A non-integer expected (or max, when it is the bound) fails
    rather than being coerced.
    """
    if expected is not None:
        if not _is_int(expected):
            return f"foreignRequestCount expected must be an integer, got {expected!r}"
        if count != expected:
            return f"Expected {expected} requests to the foreign origin, got {count}"
        return None
    if not _is_int(max_count):
        return f"foreignRequestCount needs an integer expected or max, got max {max_count!r}"
    if count > max_count:
        return f"Expected at most {max_count} requests to the foreign origin, got {count}"
    return None


def _normalize_body(body: Any, status: int | None) -> Any:
    """Normalize a mock response body for SDK compatibility.

    Conformance test fixtures may wrap arrays in objects (e.g.,
    ``{"projects": [...]}``), but the Python SDK's list operations expect a raw
    JSON array. When the body is a JSON object with a single key whose value is
    an array, unwrap it — matching the other runners' semantics.

    Success bodies only: an error body with one array-valued key is the
    unwrapped field map (``{"payload_url": ["is invalid"]}``), and unwrapping
    it would rewrite the fixture on the wire.
    """
    if (status or 200) < 400 and isinstance(body, dict) and len(body) == 1:
        (value,) = body.values()
        if isinstance(value, list):
            return value
    return body


def _project_id(item: Any) -> Any:
    """The ``id`` of a list item, or 0 when the item is not an object.

    Single-key envelope bodies (retry.json's legacy ``{"projects": []}``) no
    longer reach the SDK — ``_normalize_body`` unwraps them at the mock, in
    parity with the other runners — so list items are expected to be dicts.
    The guard remains as a backstop for any future fixture whose items are not
    objects.
    """
    return item.get("id", 0) if isinstance(item, dict) else 0


def _summarize_event_feed_page(page: dict[str, Any]) -> dict[str, Any]:
    """Flatten a poll page into top-level scalars; null and absence become boolean
    predicates because a responseBody path is a top-level key only."""
    events = page["events"]
    result: dict[str, Any] = {
        "event_count": len(events),
        "position": page["position"],
        "has_next": bool(page.get("next")),
    }
    if not events:
        return result
    first = events[0]
    result["first_event_id"] = first["id"]
    result["first_event_type"] = first["event_type"]
    result["first_recording_id"] = first["recording_id"]
    result["first_performed_by_null"] = first.get("performed_by_id") is None
    result["first_has_details"] = first.get("details") is not None
    for event in events:
        details = event.get("details")
        if not details:
            continue
        if details.get("boost_id") is not None:
            if (
                "boosted_event_id" in details
                and details["boosted_event_id"] is None
                and details.get("boosted_event_type") is None
            ):
                # A boost on the recording itself: both boosted_* members are explicit nulls.
                result["recording_boost_id"] = details["boost_id"]
                result["recording_boost_nulls"] = True
            else:
                result["boost_id"] = details["boost_id"]
                if event.get("performed_by_id") is not None:
                    result["boost_performed_by_id"] = event["performed_by_id"]
                if details.get("boosted_event_id") is not None:
                    result["boosted_event_id"] = details["boosted_event_id"]
                if details.get("boosted_event_type") is not None:
                    result["boosted_event_type"] = details["boosted_event_type"]
        if details.get("column_id") is not None:
            result["moved_column_id"] = details["column_id"]
        if details.get("previous_column_id") is not None:
            result["moved_previous_column_id"] = details["previous_column_id"]
    return result


def _summarize_inbox_page(page: dict[str, Any]) -> dict[str, Any]:
    """Flatten an inbox page into top-level scalars."""
    items = page["items"]
    result: dict[str, Any] = {
        "item_count": len(items),
        "position": page["position"],
        "has_next": bool(page.get("next")),
    }
    if not items:
        return result
    first, last = items[0], items[-1]
    result["first_addressing_id"] = first["addressing_id"]
    result["first_reason"] = first["reason"]
    result["first_event_id"] = first["event"]["id"]
    result["first_event_type"] = first["event"]["event_type"]
    result["last_addressing_id"] = last["addressing_id"]
    result["last_reason"] = last["reason"]
    return result


def _summarize_template_library_todolists(library: dict[str, Any]) -> dict[str, Any]:
    """Expose representative decoded template-library fields as portable scalars."""
    return {
        "bucket_id": library["bucket"]["id"],
        "todoset_id": library["todoset"]["id"],
        "first_todolist_id": library["todolists"][0]["id"],
    }


def _summarize_template_library_card_tables(library: dict[str, Any]) -> dict[str, Any]:
    boardset = library.get("kanban_boardset")
    card_tables = library.get("card_tables") or []
    summary: dict[str, Any] = {
        "bucket_id": library["bucket"]["id"],
        "has_kanban_boardset": boardset is not None,
        "card_tables_count": len(card_tables),
    }
    if boardset is not None:
        summary["kanban_boardset_id"] = boardset["id"]
    if card_tables:
        summary["first_card_table_id"] = card_tables[0]["id"]
    return summary


def _summarize_card_table(card_table: dict[str, Any]) -> dict[str, Any]:
    """Expose a decoded card table as portable scalars."""
    summary: dict[str, Any] = {
        "id": card_table["id"],
        "title": card_table["title"],
        "lists_count": len(card_table.get("lists") or []),
    }
    parent = card_table.get("parent")
    if parent is not None:
        summary["parent_id"] = parent["id"]
    if card_table.get("position") is not None:
        summary["position"] = card_table["position"]
    return summary


def _compact_project_attributes(body: dict[str, Any]) -> dict[str, Any]:
    """Nest the fixture's flat attributes under the project envelope, dropping the
    ones the case did not set so an omitted start_date stays off the wire."""
    return {key: body[key] for key in ("name", "description", "start_date") if key in body}


def _summarize_project_construction(construction: dict[str, Any]) -> dict[str, Any]:
    return {"id": construction["id"], "status": construction["status"]}


def _summarize_template_library_copy(copy: dict[str, Any]) -> dict[str, Any]:
    """Expose copy state and its decoded destination list as portable scalars."""
    summary = {"id": copy["id"], "status": copy["status"]}
    if copy.get("destination_todolist") is not None:
        summary["destination_todolist_id"] = copy["destination_todolist"]["id"]
    if copy.get("destination_card_table") is not None:
        summary["destination_card_table_id"] = copy["destination_card_table"]["id"]
    return summary


def _summarize_templatification(templatification: dict[str, Any]) -> dict[str, Any]:
    summary = {"id": templatification["id"], "status": templatification["status"]}
    if templatification.get("destination_todolist") is not None:
        summary["destination_todolist_id"] = templatification["destination_todolist"]["id"]
    if templatification.get("destination_card_table") is not None:
        summary["destination_card_table_id"] = templatification["destination_card_table"]["id"]
    return summary


def _summarize_todolist(todolist: dict[str, Any]) -> dict[str, Any]:
    """Expose a decoded to-do list as portable scalars."""
    return {"id": todolist["id"], "title": todolist["title"]}


def _summarize_pings(result: Any) -> dict[str, Any]:
    """Flatten a Ping list into top-level scalars, for the reason
    `_summarize_projects` gives. The ids and the first room_url show the array
    was decoded in the order served, not merely received."""
    pings = list(result)
    return {
        "ping_count": len(pings),
        "first_ping_id": pings[0]["id"] if pings else 0,
        "last_ping_id": pings[-1]["id"] if pings else 0,
        "first_ping_room_url": pings[0]["room_url"] if pings else "",
    }


def _summarize_projects(result: Any) -> dict[str, Any]:
    """Flatten an accumulated project list into top-level scalars.

    Flat and scalar because that is the only path form every runner can resolve:
    Go and TypeScript read a responseBody path as a top-level key with no dot
    splitting, and the Swift and Kotlin navigators descend through objects only,
    so neither a dotted path nor an array index is portable.

    It exists so a fixture can prove the items of a followed page were
    ACCUMULATED, not merely fetched. requestCount only sees that the second
    request happened, and meta.totalCount is the X-Total-Count header rather
    than the item count, so an SDK that fetched page 2 and discarded its body
    satisfies both.

    The returned dict replaces the ListResult for BOTH assertion families, so it
    carries the two whitelisted responseMeta fields under their JSON names as
    well; the responseMeta arm falls back to a mapping lookup when the result
    has no `.meta` (mirroring the Ruby runner's Hash fallback).
    """
    items = list(result)
    return {
        "project_count": len(items),
        "first_project_id": _project_id(items[0]) if items else 0,
        "last_project_id": _project_id(items[-1]) if items else 0,
        "totalCount": result.meta.total_count,
        "truncated": result.meta.truncated,
    }


def check_query_param(query: str, name: str, expected: Any) -> str | None:
    """Check one requestQueryParam assertion against a raw query string; None when it holds.

    A string expected value compares the parameter's first value, a list
    compares every value in order, and a parameter the request did not carry
    fails. Blank values are kept, so a present-but-empty parameter is not
    "missing".
    """
    values = [v for k, v in parse_qsl(query, keep_blank_values=True) if k == name]
    if not values:
        return f"Expected query parameter {name!r}, but the request did not carry it"
    if isinstance(expected, list):
        want = [str(v) for v in expected]
        if values != want:
            return f"Expected query parameter {name!r} = {want!r}, got {values!r}"
        return None
    if values[0] != str(expected):
        return f"Expected query parameter {name!r} = {str(expected)!r}, got {values[0]!r}"
    return None


# The query every Search case is dispatched with. Fixed in the runner for the
# same reason UPCOMING_WINDOW_START is.
SEARCH_QUERY = "Leto"


def _summarize_search(result: Any) -> dict[str, Any]:
    """Flatten a search result list into top-level scalars, one group per branch
    of BC3's polymorphic search projection.

    Flat and scalar for the reason _summarize_projects gives. Boolean for a
    second reason: the response is an ARRAY and no assertion type expresses
    absence inside one — there is headerAbsent and requestBodyAbsent, but no
    responseBodyAbsent — and the file-attachment branch is recognized precisely
    BY the absence of the five envelope keys. Encoding that as a boolean is the
    established idiom (last_has_upload).

    Each hit is selected by predicate rather than by index, so a fixture can
    present one branch alone and still assert the others report honestly.

    Python is lenient — `search` hands back the parsed dicts verbatim — so this
    reads the wire keys directly; the strict tiers (Swift, Kotlin) build the same
    summary out of decoded models, which is where the contract is enforced.
    """
    results = list(result)

    def find(pred) -> dict:
        return next((r for r in results if pred(r)), {})

    generic = find(lambda r: r.get("type") is not None)
    attachment = find(lambda r: r.get("type") is None)
    upload_line = find(lambda r: r.get("type") == "Chat::Lines::Upload")
    needle = find(lambda r: r.get("type") == "Gauge::Needle")
    kanban = find(lambda r: r.get("type") == "Kanban::Column")

    upload_attachment = (upload_line.get("attachments") or [{}])[0]
    needle_attachment = (needle.get("attachments") or [{}])[0]

    def narrow(value) -> int:
        # Narrowed HERE, not by the SDK: Python has no typed search model, so a
        # float-spelled 1920.0 reaches the caller as a float. The narrowing is
        # load-bearing in the statically-typed tiers (Go, Kotlin, Swift), where
        # the model declares an integer and a plain int decode would throw.
        return int(value) if value is not None else 0

    return {
        "result_count": len(results),
        "bubble_up_url_count": sum(1 for r in results if r.get("bubble_up_url") is not None),
        # The generic recording envelope — the control group.
        "generic_type": generic.get("type") or "",
        "generic_has_id": generic.get("id") is not None,
        "generic_has_title": generic.get("title") is not None,
        "generic_has_type": generic.get("type") is not None,
        "generic_has_url": generic.get("url") is not None,
        "generic_has_app_url": generic.get("app_url") is not None,
        # The file-attachment branch: searches/_attachment.json.jbuilder writes
        # its own projection, so the absence of a type IS the discriminator.
        "attachment_has_id": attachment.get("id") is not None,
        "attachment_has_title": attachment.get("title") is not None,
        "attachment_has_type": attachment.get("type") is not None,
        "attachment_has_url": attachment.get("url") is not None,
        "attachment_has_app_url": attachment.get("app_url") is not None,
        "attachment_has_content": attachment.get("content") is not None,
        "attachment_has_description": attachment.get("description") is not None,
        "attachment_filename": attachment.get("filename") or "",
        "attachment_content_type": attachment.get("content_type") or "",
        "attachment_byte_size": attachment.get("byte_size") or 0,
        "attachment_previewable": attachment.get("previewable") or False,
        "attachment_width": narrow(attachment.get("width")),
        "attachment_height": narrow(attachment.get("height")),
        # The chat upload line: a bespoke six-key attachments aggregate carrying
        # title/url and NONE of the rich-text id/sgid/preview keys.
        "upload_line_type": upload_line.get("type") or "",
        "upload_boosts_count": upload_line.get("boosts_count") or 0,
        "upload_attachment_filename": upload_attachment.get("filename") or "",
        "upload_attachment_has_title": upload_attachment.get("title") is not None,
        "upload_attachment_has_id": upload_attachment.get("id") is not None,
        "upload_attachment_has_sgid": upload_attachment.get("sgid") is not None,
        # The gauge needle: the same attachments key carrying the OTHER variant
        # — the rich-text one, with id and sgid populated.
        "needle_type": needle.get("type") or "",
        "needle_color": needle.get("color") or "",
        "needle_position": needle.get("position") or 0,
        "needle_comments_count": needle.get("comments_count") or 0,
        "needle_comment_count": needle.get("comment_count") or 0,
        "needle_boosts_count": needle.get("boosts_count") or 0,
        "needle_attachment_has_id": needle_attachment.get("id") is not None,
        "needle_attachment_has_sgid": needle_attachment.get("sgid") is not None,
        "needle_attachment_width": narrow(needle_attachment.get("width")),
        # The kanban list: list-partial keys over the envelope, on_hold nested,
        # and a color emitted unconditionally with a null value.
        "kanban_type": kanban.get("type") or "",
        "kanban_position": kanban.get("position") or 0,
        "kanban_cards_count": kanban.get("cards_count") or 0,
        "kanban_comment_count": kanban.get("comment_count") or 0,
        "kanban_subscriber_count": len(kanban.get("subscribers") or []),
        "kanban_has_color": kanban.get("color") is not None,
        "kanban_has_on_hold": kanban.get("on_hold") is not None,
        "kanban_on_hold_cards_count": (kanban.get("on_hold") or {}).get("cards_count") or 0,
    }


def _require_link(link: str | None) -> str:
    # The schema requires `link` on every ByLink case; a case reaching here
    # without one would otherwise send None and pass on the usage error.
    if link is None:
        raise ValueError("a link sibling case requires a link")
    return link


def case_origin(overrides: dict | None) -> str:
    """The origin of the case's client (configOverrides.baseUrl, else the default).

    Normalized to httpx's canonical request-URL form (lowercase scheme/host,
    default port dropped). It is both the mock route's origin and what a
    leading `{origin}` in a case's `link` stands for.
    """
    base_url = (overrides or {}).get("baseUrl", "https://3.basecampapi.com")
    parsed = urlparse(base_url)
    scheme = parsed.scheme.lower()
    host = (parsed.hostname or "").lower()
    # urlparse's hostname strips IPv6 brackets; restore them, matching
    # how httpx renders the request URL (http://[::1]:3000).
    if ":" in host:
        host = f"[{host}]"
    default_port = {"http": 80, "https": 443}.get(scheme)
    port = f":{parsed.port}" if parsed.port and parsed.port != default_port else ""
    return f"{scheme}://{host}{port}"


def resolve_link(link: str | None, overrides: dict | None) -> str | None:
    """A case's link with its `{origin}` replaced by the case's origin.

    `{{foreignOrigin}}` becomes the second mock origin, as in a mock's headers.

    Not only a leading one: "leading whitespace is refused" writes ` {origin}/...`.
    """
    if link is None:
        return link
    origin = case_origin(overrides)
    return link.replace("{origin}", origin, 1).replace(_FOREIGN_ORIGIN_TOKEN, foreign_origin_for(origin))


class OperationMapper:
    """Maps conformance operation names to SDK calls."""

    def __init__(self, account_client):
        self._account = account_client

    def _page_chain(
        self, read: Any, continuation: str | None, follow_next: int, first_page: int | None, page_of: Any = None
    ) -> Any:
        """Read a page, then follow its next ``follow_next`` times, stopping early on the last page.

        ``read(continuation, page)`` sends one page read. Only the first call
        gets the case's ``configOverrides.page`` (when positive); every
        followed continuation is passed back through ``str``, the form a
        caller persists, with no page. Returns the last result read.
        """
        pinned = first_page if isinstance(first_page, int) and first_page > 0 else None
        if continuation is not None and continuation.startswith("{origin}"):
            # The case's literal continuation names the mock server as {origin}.
            continuation = self._mock_origin() + continuation[len("{origin}") :]
        result = read(continuation, pinned)
        for _ in range(follow_next or 0):
            current = page_of(result) if page_of else result
            if current.next is None:
                break
            result = read(str(current.next), None)
        return result

    def _mock_origin(self) -> str:
        """The configured base URL's origin: the mock server, which fixtures write as {origin}."""
        base = httpx.URL(self._account.config.base_url)
        return f"{base.scheme}://{base.netloc.decode('ascii')}"

    def _summarize_page(self, page: Any) -> dict[str, Any]:
        """The responseMeta keys of a page read, its next relative to the mock origin."""
        origin = self._mock_origin()
        next_value = page.next
        if next_value is not None and next_value.startswith(origin):
            next_value = "{origin}" + next_value[len(origin) :]
        return {
            "itemCount": len(page.items),
            "hasNext": page.has_next,
            "next": next_value,
            "totalCount": page.total_count,
        }

    def __call__(
        self,
        operation: str,
        *,
        path_params: dict,
        query_params: dict,
        body: dict | None,
        path: str = "",
        max_items: int | None = None,
        page: int | None = None,
        request_options: basecamp.RequestOptions | None = None,
        continuation: str | None = None,
        follow_next: int = 0,
        link: str | None = None,
    ) -> Any:
        if request_options is not None and operation not in REQUEST_OPTIONS_OPERATIONS:
            raise ValueError(
                f"requestOptions not forwarded for operation {operation}; add it to REQUEST_OPTIONS_OPERATIONS"
            )
        ro = request_options
        match operation:
            # Link siblings (SPEC section 24). The case's link string becomes
            # the kind's typed value, as a caller rebuilding a persisted link
            # would; validation, not the type, refuses a wrong one at runtime.
            case "GetBookmarkByLink":
                return self._account.bookmarks.get_bookmark_by_link(
                    BookmarkLink(_require_link(link)), request_options=ro
                )
            case "BookmarkReadableByLink":
                return self._account.bookmarks.bookmark_readable_by_link(
                    BookmarkLink(_require_link(link)), request_options=ro
                )
            case "DeleteBookmarkByLink":
                return self._account.bookmarks.delete_bookmark_by_link(
                    BookmarkLink(_require_link(link)), request_options=ro
                )
            case "CreateBubbleUpByLink":
                return self._account.bubble_ups.create_bubble_up_by_link(
                    BubbleUpLink(_require_link(link)), at=(body or {}).get("at"), request_options=ro
                )
            case "MarkReadableReadByLink":
                return self._account.my_notifications.mark_readable_read_by_link(
                    UnreadLink(_require_link(link)), request_options=ro
                )
            case "UnsubscribeByLink":
                return self._account.subscriptions.unsubscribe_by_link(
                    SubscriptionLink(_require_link(link)), request_options=ro
                )
            case "CompleteTodoByLink":
                return self._account.todos.complete_by_link(TodoCompletionLink(_require_link(link)), request_options=ro)
            case "DownloadURL":
                if not path:
                    raise ValueError("DownloadURL test case requires a non-empty path")
                raw_url = "https://storage.3.basecamp.com" + path
                return self._account.download_url(raw_url)
            case "ListProjects":
                # A pinned page and a max_items cap are independent knobs;
                # the plain no-argument arity stays exercised when the fixture
                # carries neither. Every page the fixture names is forwarded,
                # 0 and negatives too: the SDK, not the runner, must leave a
                # non-positive page off the walk's first request (SPEC section 8).
                if max_items or page is not None:
                    return _summarize_projects(
                        self._account.projects.list(max_items=max_items, page=page, request_options=ro)
                    )
                return _summarize_projects(self._account.projects.list(request_options=ro))
            case "Search":
                # Consumed and summarized HERE for the same reason ListProjects
                # is: the summary is what lets a fixture assert on the hits.
                return _summarize_search(self._account.search.search(q=SEARCH_QUERY))
            case "GetProject":
                return self._account.projects.get(project_id=path_params["projectId"], request_options=ro)
            case "ListRecentProjects":
                return self._account.projects.list_recent_projects()
            case "JoinProject":
                return self._account.projects.join_project(project_id=path_params["projectId"])
            case "RecordProjectVisit":
                return self._account.projects.record_project_visit(project_id=path_params["projectId"])
            case "ListPings":
                return _summarize_pings(self._account.pings.list())
            case "CreatePing":
                return self._account.pings.create(
                    user_ids=body["user_ids"],
                    new_group=body.get("new_group"),
                )
            case "CreateEmbed":
                return self._account.embeds.create(url=body["url"])
            case "ListHillChartVersions":
                return self._account.hill_charts.list_versions(todoset_id=path_params["todosetId"])
            case "CreateHillChartVersion":
                return self._account.hill_charts.create_version(
                    todoset_id=path_params["todosetId"],
                    **{key: body[key] for key in ("description", "dots", "subscriptions") if key in body},
                )
            case "ListDoors":
                return self._account.doors.list(bucket_id=path_params["bucketId"])
            case "GetDoor":
                return self._account.doors.get(door_id=path_params["doorId"])
            case "CreateDoor":
                return self._account.doors.create(
                    bucket_id=path_params["bucketId"],
                    **{key: body[key] for key in ("door", "visible_to_clients") if key in body},
                )
            case "UpdateDoor":
                return self._account.doors.update(
                    door_id=path_params["doorId"],
                    **{key: body[key] for key in ("door", "visible_to_clients") if key in body},
                )
            case "DeleteDoor":
                return self._account.doors.delete(door_id=path_params["doorId"])
            case "GetHillChartVersion":
                return self._account.hill_charts.get_version(
                    todoset_id=path_params["todosetId"], version_id=path_params["versionId"]
                )
            case "GetRecording":
                return self._account.recordings.get(recording_id=path_params["recordingId"])
            case "GetEmbed":
                return self._account.embeds.get(sgid=path_params["sgid"])
            case "GetTemplateLibraryTodolists":
                return _summarize_template_library_todolists(self._account.templates.get_library_todolists())
            case "GetTemplateLibraryCardTables":
                return _summarize_template_library_card_tables(self._account.templates.get_library_card_tables())
            case "CreateTemplateLibraryCardTable":
                return _summarize_card_table(self._account.templates.create_library_card_table(name=body["name"]))
            case "CreateTemplateLibraryTodolist":
                return _summarize_todolist(
                    self._account.templates.create_library_todolist(
                        name=body["name"],
                        description=body.get("description"),
                    )
                )
            case "CreateTemplatification":
                return _summarize_templatification(
                    self._account.templates.create_templatification(
                        bucket_id=path_params["bucketId"],
                        recording_id=path_params["recordingId"],
                        template_name=body.get("template_name"),
                        copy_comments=body.get("copy_comments"),
                        copy_assignments=body.get("copy_assignments"),
                        move_cards_to_triage=body.get("move_cards_to_triage"),
                    )
                )
            case "GetTemplatification":
                return _summarize_templatification(
                    self._account.templates.get_templatification(
                        bucket_id=path_params["bucketId"],
                        recording_id=path_params["recordingId"],
                        templatification_id=path_params["templatificationId"],
                    )
                )
            case "CreateTemplateLibraryCopy":
                return _summarize_template_library_copy(
                    self._account.templates.create_library_copy(
                        template_recording_id=body["template_recording_id"],
                        destination_parent_id=body.get("destination_parent_id"),
                        destination_project_id=body.get("destination_project_id"),
                        adding_people_confirmed=body.get("adding_people_confirmed"),
                    )
                )
            case "CreateProjectFromTemplate":
                return _summarize_project_construction(
                    self._account.templates.create_project(
                        template_id=path_params["templateId"],
                        project=_compact_project_attributes(body),
                    )
                )
            case "GetTemplateLibraryCopy":
                return _summarize_template_library_copy(
                    self._account.templates.get_library_copy(copy_id=path_params["copyId"])
                )
            case "PollEvents":
                return _summarize_event_feed_page(self._account.event_feed.poll_events(since="now"))
            case "PollInbox":
                return _summarize_inbox_page(self._account.event_feed.poll_inbox(since="now"))
            case "CreateStreamTicket":
                ticket = self._account.event_feed.create_stream_ticket()
                return {"ticket": ticket["ticket"], "expires_in": ticket["expires_in"], "url": ticket["url"]}
            case "CreateProject":
                return self._account.projects.create(name=body["name"], request_options=ro)
            case "UpdateProject":
                return self._account.projects.update(project_id=path_params["projectId"], name=body["name"])
            case "TrashProject":
                return self._account.projects.trash(project_id=path_params["projectId"], request_options=ro)
            case "ListTodos":
                return self._account.todos.list(todolist_id=path_params["todolistId"])
            case "GetTodo":
                return self._account.todos.get(todo_id=path_params["todoId"])
            case "CreateTodo":
                return self._account.todos.create(
                    todolist_id=path_params["todolistId"], content=body["content"], request_options=ro
                )
            case "ListTodosetTodos":
                return self._account.todos.list_todoset_todos(
                    bucket_id=path_params["bucketId"], todoset_id=path_params["todosetId"]
                )
            case "CreateTodosetTodo":
                return self._account.todos.create_todoset_todo(
                    bucket_id=path_params["bucketId"], todoset_id=path_params["todosetId"], content=body["content"]
                )
            case "CompleteTodo":
                return self._account.todos.complete(todo_id=path_params["todoId"])
            case "Subscribe":
                return self._account.subscriptions.subscribe(recording_id=path_params["recordingId"])
            case "ListMyBookmarks":
                return self._account.bookmarks.list_my_bookmarks()
            case "ListMyAssignmentsByProject":
                return self._account.my_assignments.list_my_assignments_by_project()
            case "ListMyAssigningsByProject":
                return self._account.my_assignments.list_my_assignings_by_project()
            case "ListMyOverdueAssignings":
                return self._account.my_assignments.list_my_overdue_assignings()
            case "ListMyCompletedAssignings":
                return self._account.my_assignments.list_my_completed_assignings()
            case "ListMyCompletedAssignments":
                return self._account.my_assignments.list_my_completed_assignments()
            # By-project lists page by an opaque cursor, so there is no first page to pin.
            case "ListMyAssignmentsByProjectPage":
                return self._summarize_page(
                    self._page_chain(
                        lambda c, _p: self._account.my_assignments.list_my_assignments_by_project_page(continuation=c),
                        continuation,
                        follow_next,
                        None,
                    )
                )
            case "ListMyDrafts":
                return self._account.drafts.list_my_drafts()
            case "GetMyNote":
                return self._account.my_notes.get_my_note()
            case "PrioritizeAssignment":
                return self._account.my_assignments.prioritize_assignment(id=body["id"])
            case "DeprioritizeAssignment":
                return self._account.my_assignments.deprioritize_assignment(recording_id=path_params["recordingId"])
            case "ReorderUpNext":
                return self._account.my_assignments.reorder_up_next(
                    source_id=body["source_id"], position=body["position"]
                )
            case "GetCalendar":
                return self._account.calendars.get_calendar(calendar_id=path_params["calendarId"])
            case "UpdateBoost":
                return self._account.boosts.update_boost(boost_id=path_params["boostId"], content=body["content"])
            case "UpdateCalendar":
                return self._account.calendars.update_calendar(
                    calendar_id=path_params["calendarId"], calendar=body["calendar"]
                )
            case "UpdateMyNote":
                return self._account.my_notes.update_my_note(note=body["note"])
            case "UpdateProjectClientAccess":
                return self._account.people.update_project_client_access(
                    project_id=path_params["projectId"],
                    grant=(body or {}).get("grant"),
                    revoke=(body or {}).get("revoke"),
                    create=(body or {}).get("create"),
                )
            case "EnableProjectClients":
                return self._account.people.enable_project_clients(project_id=path_params["projectId"])
            case "DisableProjectClients":
                return self._account.people.disable_project_clients(project_id=path_params["projectId"])
            case "GetBookmark":
                return self._account.bookmarks.get_bookmark(recording_id=path_params["recordingId"])
            case "CreateBookmark":
                return self._account.bookmarks.create_bookmark(recording_id=path_params["recordingId"])
            case "DeleteBookmark":
                return self._account.bookmarks.delete_bookmark(recording_id=path_params["recordingId"])
            case "GetBubbleUp":
                return self._account.bubble_ups.get_bubble_up(recording_id=path_params["recordingId"])
            case "CreateBubbleUp":
                return self._account.bubble_ups.create_bubble_up(
                    recording_id=path_params["recordingId"], at=(body or {}).get("at")
                )
            case "DeleteBubbleUp":
                return self._account.bubble_ups.delete_bubble_up(recording_id=path_params["recordingId"])
            case "SpotlightRecording":
                return self._account.recordings.spotlight(recording_id=path_params["recordingId"])
            case "UnspotlightRecording":
                return self._account.recordings.unspotlight(recording_id=path_params["recordingId"])
            case "ListFolders":
                return self._account.folders.list_folders()
            case "GetFolder":
                return self._account.folders.get_folder(folder_id=path_params["folderId"])
            case "CreateFolder":
                return self._account.folders.create_folder(name=body.get("name"), project_ids=body.get("project_ids"))
            case "UpdateFolder":
                return self._account.folders.update_folder(folder_id=path_params["folderId"], name=body["name"])
            case "DeleteFolder":
                return self._account.folders.delete_folder(folder_id=path_params["folderId"])
            case "UpdateTodo":
                return self._account.todos.update(
                    todo_id=path_params["todoId"],
                    request_options=ro,
                    **{k: body[k] for k in _TODO_WRITE_FIELDS if k in body},
                )
            case "UpdateTodolist":
                # Synthetic scenario key (not a wire op): the update
                # composite, one PUT of the fields the fixture sets.
                return self._account.todolists.update(
                    id=path_params["id"],
                    **{k: body[k] for k in _TODOLIST_WRITE_FIELDS if k in body},
                )
            # `url`, `highlighted` and `status` are the three #641 members. The
            # write spelling is `url`; `join_url` is read-only and BC3 drops it
            # from a write body without complaining.
            case "CreateScheduleEntry":
                return self._account.schedules.create_entry(
                    schedule_id=path_params["scheduleId"],
                    **{k: body[k] for k in _SCHEDULE_ENTRY_CREATE_FIELDS if k in body},
                )
            case "ReplaceScheduleEntry":
                # The raw single PUT, no read-before-write. Only keys the
                # fixture carries are passed: the replace sends an explicit
                # clear for an unset summary, description or all_day, while an
                # unset participant_ids, url or highlighted stays off the wire.
                return self._account.schedules.replace_entry(
                    entry_id=path_params["entryId"],
                    **{k: body[k] for k in _SCHEDULE_ENTRY_WRITE_FIELDS if k in body},
                )
            case "UpdateScheduleEntry":
                # Synthetic scenario key (not a wire op): the update
                # composite, a read that refuses a recurring entry, then one
                # PUT of the fields the fixture sets.
                return self._account.schedules.update_entry(
                    entry_id=path_params["entryId"],
                    **{k: body[k] for k in _SCHEDULE_ENTRY_WRITE_FIELDS if k in body},
                )
            case "EditScheduleEntry":
                # Synthetic scenario key (not a wire op): drive the edit
                # context manager, assigning each fixture requestBody key
                # onto the same-named attribute. Assignment is what puts a
                # field on the wire, so absence stays absence.
                with self._account.schedules.edit_entry(entry_id=path_params["entryId"]) as entry:
                    for key in _SCHEDULE_ENTRY_WRITE_FIELDS:
                        if key in body:
                            setattr(entry, key, body[key])
                return entry.result
            case "CreateCard":
                return self._account.cards.create(
                    column_id=path_params["columnId"],
                    **{k: body[k] for k in _CARD_WRITE_FIELDS if k in body},
                )
            case "UpdateCard":
                # The update composite: one PUT of the fields the fixture sets.
                return self._account.cards.update(
                    card_id=path_params["cardId"],
                    **{k: body[k] for k in _CARD_WRITE_FIELDS if k in body},
                )
            case "UpdateCardVerbatim":
                # Raw single PUT, no read-before-write.
                return self._account.cards.update_verbatim(
                    card_id=path_params["cardId"],
                    **{k: body[k] for k in _CARD_WRITE_FIELDS if k in body},
                )
            case "EditTodo":
                # Synthetic scenario key (not a wire op): drive the edit
                # context manager, assigning each fixture requestBody key
                # onto the same-named attribute. An empty requestBody assigns
                # nothing, so no PUT is sent and the result is the read.
                with self._account.todos.edit(todo_id=path_params["todoId"], request_options=ro) as t:
                    for key in _TODO_WRITE_FIELDS:
                        if key in body:
                            setattr(t, key, body[key])
                return t.result
            case "EditTodoInPlace":
                # Appends each fixture id to the seeded assignee list in
                # place, never assigning it.
                with self._account.todos.edit(todo_id=path_params["todoId"]) as t:
                    t.assignee_ids.extend(body.get("assignee_ids", []))
                return t.result
            case "ReplaceTodo":
                return self._account.todos.replace(
                    todo_id=path_params["todoId"],
                    **{k: body[k] for k in _TODO_WRITE_FIELDS if k in body},
                )
            case "EditTodolist":
                # Synthetic scenario key (not a wire op): drive the edit
                # context manager, assigning each fixture requestBody key
                # onto the same-named attribute.
                with self._account.todolists.edit(id=path_params["id"]) as tl:
                    for key in _TODOLIST_WRITE_FIELDS:
                        if key in body:
                            setattr(tl, key, body[key])
                return tl.result
            case "ReplaceTodolist":
                # The raw single PUT, no read-before-write. Scenario key only:
                # the wire op is UpdateTodolistOrGroup, renamed to `replace`
                # so the plain `update` can be the one-PUT composite.
                return self._account.todolists.replace(
                    id=path_params["id"],
                    **{k: body[k] for k in _TODOLIST_WRITE_FIELDS if k in body},
                )
            case "UpdateDocument":
                # Synthetic scenario key (not a wire op): the update
                # composite, one PUT of the fields the fixture sets.
                return self._account.documents.update(
                    document_id=path_params["documentId"],
                    **{k: body[k] for k in (*_DOCUMENT_WRITE_FIELDS, "content_version") if k in body},
                )
            case "UpdateMessage":
                return self._account.messages.update(
                    message_id=path_params["messageId"],
                    **{k: body[k] for k in ("subject", "content", "category_id", "content_version") if k in body},
                )
            case "EditDocument":
                # Synthetic scenario key (not a wire op): drive the edit
                # context manager, assigning each fixture requestBody key
                # onto the same-named attribute.
                with self._account.documents.edit(document_id=path_params["documentId"]) as doc:
                    for key in _DOCUMENT_WRITE_FIELDS:
                        if key in body:
                            setattr(doc, key, body[key])
                return doc.result
            case "UpdateCloudFile":
                # Only the fixture's keys are passed; an unset title or
                # description stays off the wire.
                return self._account.cloud_files.update_cloud_file(
                    cloud_file_id=path_params["cloudFileId"],
                    **{k: body[k] for k in ("url", "service", "title", "description") if k in body},
                )
            case "UpdateGoogleDocument":
                return self._account.google_documents.update_google_document(
                    google_document_id=path_params["googleDocumentId"],
                    **{k: body[k] for k in ("url", "document_type", "title", "description") if k in body},
                )
            case "ReplaceDocument":
                # The raw single PUT, no read-before-write: the replace sends
                # an unset title or content as "".
                return self._account.documents.replace(
                    document_id=path_params["documentId"],
                    **{k: body[k] for k in (*_DOCUMENT_WRITE_FIELDS, "content_version") if k in body},
                )
            case "GetTimesheetEntry":
                return self._account.timesheets.get(entry_id=path_params["entryId"])
            case "DestroyTimesheetEntry":
                return self._account.timesheets.destroy(entry_id=path_params["entryId"])
            case "GetProjectTimeline":
                return self._account.timeline.get_project_timeline(project_id=path_params["projectId"])
            case "GetProjectTimesheet":
                return self._account.timesheets.for_project(project_id=path_params["projectId"])
            case "UpdateTimesheetEntry":
                return self._account.timesheets.update(
                    entry_id=path_params["entryId"],
                    date=body.get("date") if body else None,
                    hours=body.get("hours") if body else None,
                    description=body.get("description") if body else None,
                )
            case "ListWebhooks":
                return self._account.webhooks.list(bucket_id=path_params["bucketId"])
            case "CreateWebhook":
                return self._account.webhooks.create(
                    bucket_id=path_params["bucketId"],
                    payload_url=body["payload_url"],
                    types=body["types"],
                )
            case "GetProgressReport":
                return self._account.reports.progress(
                    date=query_params.get("date"),
                    since=query_params.get("since"),
                    until=query_params.get("until"),
                )
            case "GetPersonProgress":
                return self._account.reports.person_progress(person_id=path_params["personId"])
            # Single-page reads (SPEC section 8): the case's continuation goes to
            # the first call verbatim, then each next is passed back through its
            # string form followNext times. Assertions read the last page.
            case "ListProjectsPage":
                page_result = self._page_chain(
                    lambda c, p: self._account.projects.list_page(page=p, continuation=c),
                    continuation,
                    follow_next,
                    page,
                )
                return self._summarize_page(page_result)
            # q comes from the case's queryParams when it names one, else None:
            # given a continuation, a page read needs no q (the continuation
            # carries it); with neither, the SDK raises a usage error first.
            case "SearchPage":
                q = query_params.get("q")
                calls = 0

                def read_search(c: str | None, p: int | None) -> Any:
                    # Only the first call takes q: a followed continuation carries it.
                    nonlocal calls
                    calls += 1
                    return self._account.search.search_page(q=q if calls == 1 else None, page=p, continuation=c)

                page_result = self._page_chain(
                    read_search,
                    continuation,
                    follow_next,
                    page,
                )
                return self._summarize_page(page_result)
            case "GetPersonProgressPage":
                wrapper = self._page_chain(
                    lambda c, p: self._account.reports.person_progress_page(
                        person_id=path_params["personId"], page=p, continuation=c
                    ),
                    continuation,
                    follow_next,
                    page,
                    page_of=lambda w: w["events"],
                )
                summary = self._summarize_page(wrapper["events"])
                summary["personId"] = (wrapper.get("person") or {}).get("id")
                return summary
            # The window is fixed here rather than read from the case, which
            # predates the requestQueryParam assertion. Both bounds are required,
            # so the call cannot be made without them. The flat summary keeps the responseBody assertions
            # portable to Go and TypeScript, which resolve only top-level keys.
            case "GetUpcomingSchedule":
                return _summarize_upcoming(
                    self._account.reports.upcoming(
                        window_starts_on=UPCOMING_WINDOW_START,
                        window_ends_on=UPCOMING_WINDOW_END,
                    )
                )
            # The merged composites read their window from the case, unlike the
            # raw GetUpcomingSchedule above: the bad-window case is the point.
            # The case's time_zone is the method's argument; the composite
            # sends it on its read, which the case's assertions check.
            case "ReportsUpcomingMerged":
                return _summarize_upcoming_merged(
                    self._account.reports.upcoming_merged(
                        window_starts_on=query_params["window_starts_on"],
                        window_ends_on=query_params["window_ends_on"],
                        time_zone=query_params.get("time_zone"),
                    )
                )
            case "ReportsMyUpcomingScheduleMerged":
                return _summarize_upcoming_merged(
                    self._account.reports.my_upcoming_schedule_merged(
                        window_starts_on=query_params["window_starts_on"],
                        window_ends_on=query_params["window_ends_on"],
                        time_zone=query_params.get("time_zone"),
                    )
                )
            case "GetTool":
                return self._account.tools.get(tool_id=path_params["toolId"])
            case "CreateTool":
                return self._account.tools.create(
                    bucket_id=path_params["bucketId"],
                    tool_type=body["tool_type"],
                    title=body.get("title"),
                )
            case "EnableTool":
                return self._account.tools.enable(tool_id=path_params["toolId"])
            case "UploadsDownload":
                return self._account.uploads.download(upload_id=path_params["uploadId"])
            case "CreateUpload":
                return self._account.uploads.create(
                    vault_id=path_params["vaultId"],
                    attachable_sgid=body["attachable_sgid"],
                    **{
                        key: body[key]
                        for key in ("description", "base_name", "subscriptions", "visible_to_clients")
                        if key in body
                    },
                )
            case "CreateUploadVersion":
                # Presence-bearing, like ReplaceScheduleEntry: a key the fixture
                # omits is never passed, so an unaddressed description stays off
                # the wire while an explicit "" survives _compact (which strips
                # None only) and clears.
                return self._account.uploads.create_version(
                    upload_id=path_params["uploadId"],
                    attachable_sgid=body["attachable_sgid"],
                    **{k: body[k] for k in _UPLOAD_VERSION_WRITE_FIELDS if k in body},
                )
            case "UpdateUpload":
                return self._account.uploads.update(
                    upload_id=path_params["uploadId"],
                    **{k: body[k] for k in _UPLOAD_VERSION_WRITE_FIELDS if k in body},
                )
            case "ListUploadVersions":
                return _summarize_upload_versions(
                    self._account.uploads.list_versions(upload_id=path_params["uploadId"])
                )
            case "GetEverythingMessages":
                return self._account.everything.get_everything_messages()
            case "GetEverythingComments":
                return self._account.everything.get_everything_comments()
            case "GetEverythingCheckins":
                return self._account.everything.get_everything_checkins()
            case "GetEverythingForwards":
                return self._account.everything.get_everything_forwards()
            case "GetEverythingFiles":
                return self._account.everything.get_everything_files()
            case "GetEverythingOverdueTodos":
                return self._account.everything.get_everything_overdue_todos()
            case "GetEverythingOverdueCards":
                return self._account.everything.get_everything_overdue_cards()
            case "GetEverythingOpenTodos":
                return self._account.everything.get_everything_open_todos()
            case "GetEverythingCompletedTodos":
                return self._account.everything.get_everything_completed_todos()
            case "GetEverythingUnassignedTodos":
                return self._account.everything.get_everything_unassigned_todos()
            case "GetEverythingNoDueDateTodos":
                return self._account.everything.get_everything_no_due_date_todos()
            case "GetEverythingOpenCards":
                return self._account.everything.get_everything_open_cards()
            case "GetEverythingCompletedCards":
                return self._account.everything.get_everything_completed_cards()
            case "GetEverythingUnassignedCards":
                return self._account.everything.get_everything_unassigned_cards()
            case "GetEverythingNoDueDateCards":
                return self._account.everything.get_everything_no_due_date_cards()
            case "GetEverythingNotNowCards":
                return self._account.everything.get_everything_not_now_cards()
            case "ListForwards":
                return self._account.forwards.list(inbox_id=path_params["inboxId"])
            # #588: nine flat spellings bc3 only draws bucket-scoped. Each pins
            # the bucketId segment on the wire — the segment whose absence 404'd.
            case "ListChatbots":
                return self._account.campfires.list_chatbots(
                    bucket_id=path_params["bucketId"],
                    campfire_id=path_params["campfireId"],
                )
            case "GetChatbot":
                return self._account.campfires.get_chatbot(
                    bucket_id=path_params["bucketId"],
                    campfire_id=path_params["campfireId"],
                    chatbot_id=path_params["chatbotId"],
                )
            case "CreateChatbot":
                return self._account.campfires.create_chatbot(
                    bucket_id=path_params["bucketId"],
                    campfire_id=path_params["campfireId"],
                    service_name=body["service_name"],
                    command_url=body["command_url"],
                )
            case "UpdateChatbot":
                return self._account.campfires.update_chatbot(
                    bucket_id=path_params["bucketId"],
                    campfire_id=path_params["campfireId"],
                    chatbot_id=path_params["chatbotId"],
                    service_name=body["service_name"],
                    command_url=body["command_url"],
                )
            case "DeleteChatbot":
                return self._account.campfires.delete_chatbot(
                    bucket_id=path_params["bucketId"],
                    campfire_id=path_params["campfireId"],
                    chatbot_id=path_params["chatbotId"],
                )
            case "ListClientApprovals":
                return self._account.client_approvals.list(bucket_id=path_params["bucketId"])
            case "ListClientCorrespondences":
                return self._account.client_correspondences.list(bucket_id=path_params["bucketId"])
            case "ListClientReplies":
                return self._account.client_replies.list(
                    bucket_id=path_params["bucketId"],
                    recording_id=path_params["recordingId"],
                )
            case "GetClientReply":
                return self._account.client_replies.get(
                    bucket_id=path_params["bucketId"],
                    recording_id=path_params["recordingId"],
                    reply_id=path_params["replyId"],
                )
            case "RepositionTodolistGroup":
                return self._account.todolist_groups.reposition(
                    group_id=path_params["groupId"], position=body["position"], parent_id=body.get("parent_id")
                )
            case "CreateTodolistGroup":
                return self._account.todolist_groups.create(
                    todolist_id=path_params["todolistId"], name=body["name"], color=body.get("color")
                )
            case "UpdateTodolistGroup":
                return self._account.todolist_groups.update(
                    bucket_id=path_params["bucketId"],
                    todolist_id=path_params["todolistId"],
                    group_id=path_params["groupId"],
                    color=body["color"],
                    name=body.get("name"),
                )
            case "CreateTodolist":
                return self._account.todolists.create(
                    todoset_id=path_params["todosetId"],
                    **{k: body[k] for k in _TODOLIST_WRITE_FIELDS if k in body},
                )
            case "RepositionTodolist":
                return self._account.todolists.reposition(
                    todolist_id=path_params["todolistId"],
                    position=body["position"],
                    show_completed=body.get("show_completed"),
                    parent_id=body.get("parent_id"),
                )
            case "UncompleteTodo":
                return self._account.todos.uncomplete(todo_id=path_params["todoId"])
            case "RepositionTodo":
                return self._account.todos.reposition(
                    todo_id=path_params["todoId"], position=body["position"], parent_id=body.get("parent_id")
                )
            case "TrashRecording":
                return self._account.recordings.trash(recording_id=path_params["recordingId"])
            case "ArchiveRecording":
                return self._account.recordings.archive(recording_id=path_params["recordingId"])
            case "MarkAsRead":
                return self._account.my_notifications.mark_as_read(readables=body["readables"])
            case "UngroupTodolistGroup":
                return self._account.todolist_groups.ungroup_todolist_group(
                    todolist_id=path_params["todolistId"],
                    group_id=path_params["groupId"],
                    parent_id=query_params.get("parent_id"),
                )
            case "AssignCard":
                return self._account.cards.assign(card_id=path_params["cardId"], assignee_id=body["assignee_id"])
            case "GetMyNotificationSettings":
                return self._account.my_notifications.get_my_notification_settings()
            case "UpdateMyNotificationSettings":
                return self._account.my_notifications.update_my_notification_settings(
                    sort_pings_first=body["sort_pings_first"]
                )
            case "EnableMyNotifications":
                return self._account.my_notifications.enable_my_notifications()
            case "DisableMyNotifications":
                return self._account.my_notifications.disable_my_notifications()
            case "SnoozeMyNotifications":
                return self._account.my_notifications.snooze_my_notifications(duration=body["duration"])
            case "GetNavigationPings":
                return self._account.internal.get_navigation_pings()
            case "GetNavigationAssignments":
                return self._account.internal.get_navigation_assignments()
            case "CreateDevice":
                return self._account.internal.create_device(
                    name=body["name"], token=body["token"], platform=body["platform"], uuid=body["uuid"]
                )
            case "GetDevice":
                return self._account.internal.get_device(device_id=path_params["deviceId"])
            case "UpdateDevice":
                return self._account.internal.update_device(device_id=path_params["deviceId"], token=body["token"])
            case "DeleteDevice":
                return self._account.internal.delete_device(device_id=path_params["deviceId"])
            case "CreateReply":
                return self._account.internal.create_reply(recording_id=path_params["recordingId"], content=body["content"])
            case "ListProjectsDirectory":
                return self._account.projects.list_projects_directory()
            case "GetHome":
                return self._account.projects.get_home()
            case "GetMatchingPingGroups":
                return self._account.pings.get_matching_ping_groups(person_ids=[1049715915, 1049715916])
            case "ListProjectAutocompletables":
                return self._account.people.list_project_autocompletables(
                    project_id=path_params["projectId"],
                    people_scope="team_users",
                    include_groups=True,
                    exclude_agents=True,
                    mentionable=True,
                )
            case "ListPingAutocompletables":
                return self._account.pings.list_ping_autocompletables()
            # Same fixed window as GetUpcomingSchedule, for the same reason.
            case "GetMyUpcomingSchedule":
                return self._account.reports.get_my_upcoming_schedule(
                    window_starts_on=UPCOMING_WINDOW_START,
                    window_ends_on=UPCOMING_WINDOW_END,
                )
            case "GetTodolistOrGroup":
                # One flat shape for both variants (#544): the same GET answers
                # for a to-do list and for a group inside one. Returned as the
                # case result so the responseBody assertions read what the SDK
                # actually handed back — a read that yielded nothing fails here
                # rather than passing quietly.
                return self._account.todolists.get(id=path_params["id"])
            case "ListTodolistGroups":
                # The group list is an array of that same flat shape. Dispatch
                # convention, stated in the fixture's own description: the FIRST
                # element is the result, so the responseBody paths read element
                # 0. An empty list is a failure rather than a silent pass —
                # every one of those assertions would otherwise read None off a
                # missing element and only the expected values would differ.
                groups = self._account.todolist_groups.list(todolist_id=path_params["todolistId"])
                if not groups:
                    raise ValueError("ListTodolistGroups returned no groups; the first element is the case result")
                return groups[0]
            case "RecordingsSummarize":
                # The composite's own projection is the case result: the
                # responseBody paths read the summary the SDK built, not a
                # payload the mock handed back. See SPEC section 18 and
                # Appendix F.
                return self._account.recordings.summarize(
                    bucket_id=path_params["bucketId"],
                    recording_id=path_params["recordingId"],
                    event_type=path_params.get("eventType"),
                    recording_type=path_params.get("recordingType"),
                )
            case "RecordingsMoveAndWait":
                return self._account.recordings.move_and_wait(
                    recording_id=path_params["recordingId"],
                    filing_destination_id=body["filing_destination_id"],
                )
            case "RecordingsCopyAndWait":
                return self._account.recordings.copy_and_wait(
                    recording_id=path_params["recordingId"],
                    filing_destination_id=body["filing_destination_id"],
                )
            case "CommentsCreateWithMentions":
                return self._account.comments.create_with_mentions(
                    recording_id=path_params["recordingId"],
                    content=body["content"],
                    mentions=body.get("mentions"),
                )
            case "AttachmentsUpload":
                # The composite's own result is the case result, so the
                # responseBody paths read the UploadedAttachment it built.
                return self._account.attachments.upload(
                    body["data"].encode("utf-8"),
                    filename=body["filename"],
                    content_type=body["contentType"],
                )
            case "UploadDirectUpload":
                return self._account.attachments.upload_direct_upload(
                    attachable_sgid=path_params["attachableSgid"],
                    content=body["data"].encode("utf-8"),
                    content_type=body["contentType"],
                    request_options=ro,
                )
            case "CreateDirectUpload":
                return self._account.attachments.create_direct_upload(blob=body["blob"])
            case _:
                raise ValueError(f"Unknown operation: {operation}")


@dataclass
class TestResult:
    name: str
    passed: bool
    message: str | None = None


class TestRunner:
    def __init__(self, test_case: dict, tracker: TestTracker, mapper: Any):
        self._test = test_case
        self._tracker = tracker
        self._mapper = mapper
        # Requests the foreign origin received (foreignRequestCount).
        self.foreign_count = 0
        self.foreign_origin = ""
        # The index of the case's own first request: priorCalls' requests come
        # first, and the implicit path and method checks read the case's own.
        self.own_first = 0

    def run(self) -> TestResult:
        self._tracker.reset()

        # Defense-in-depth backstop for the operationally-harmful mockResponses
        # shapes (neither mode set → served as a normal HTTP response; or both
        # active). The AUTHORITATIVE oneOf enforcement is
        # `make conformance-fixtures-check` (check-jsonschema against
        # conformance/schema.json), which runs before the runners; it rejects
        # {status, networkError:false} and non-true networkError values that this
        # truthiness backstop intentionally lets through for cross-runner parity.
        for i, r in enumerate(self._test.get("mockResponses", [])):
            has_status = "status" in r
            has_network_error = r.get("networkError") is True
            if has_status == has_network_error:
                return TestResult(
                    self._test["name"],
                    False,
                    f"mockResponses[{i}] must set exactly one of status or networkError",
                )
            # Header tokens are checked here, before dispatch: a resolver error raised
            # while serving would reach the SDK as a transport error, and an errorRaised
            # case would count it as the error it expects.
            for name, value in r.get("headers", {}).items():
                try:
                    resolve_header_value(value, time.time(), FOREIGN_ORIGIN_CANDIDATES[0])
                except ValueError as e:
                    return TestResult(
                        self._test["name"], False, f"fixture error: mockResponses[{i}].headers.{name}: {e}"
                    )

        with respx.mock:
            self._setup_mock_responses()

            # SPEC section 19 priorCalls: made first, in order, on the same
            # client, for what one call leaves on it for the next. A prior call
            # that fails fails the case as a fixture error.
            for i, prior in enumerate(self._test.get("priorCalls", [])):
                try:
                    self._mapper(
                        prior["operation"],
                        path_params=prior.get("pathParams", {}),
                        query_params=prior.get("queryParams", {}),
                        body=prior.get("requestBody"),
                        path=prior.get("path", ""),
                        request_options=request_options_for(prior.get("requestOptions")),
                    )
                except Exception as e:
                    return TestResult(
                        self._test["name"],
                        False,
                        f"fixture error: priorCalls[{i}] ({prior['operation']}) failed: {type(e).__name__}: {e}",
                    )
            self.own_first = self._tracker.request_count

            try:
                result = self._mapper(
                    self._test["operation"],
                    path_params=self._test.get("pathParams", {}),
                    query_params=self._test.get("queryParams", {}),
                    body=self._test.get("requestBody"),
                    path=self._test.get("path", ""),
                    max_items=(self._test.get("configOverrides") or {}).get("maxItems"),
                    page=(self._test.get("configOverrides") or {}).get("page"),
                    request_options=request_options_for(self._test.get("requestOptions")),
                    continuation=self._test.get("continuation"),
                    follow_next=self._test.get("followNext", 0),
                    link=resolve_link(self._test.get("link"), self._test.get("configOverrides")),
                )
                return self._verify_assertions(result=result, error=None)
            except Exception as e:
                return self._verify_assertions(result=None, error=e)

    def _setup_mock_responses(self) -> None:
        # Installed even when the queue is empty: a refusal case asserts
        # requestCount 0, and without the recorder a request that slipped out
        # would go unseen and the assertion would hold vacuously.
        responses = self._test.get("mockResponses", [])
        paginates = self._auto_paginates()
        response_queue = list(responses)
        call_count = [0]
        origin = self._api_origin()
        self.foreign_origin = foreign_origin_for(origin)

        def side_effect(request: httpx.Request) -> httpx.Response:
            # read() first: a streamed upload body (a RequestBody file or
            # stream) is not in request.content until it has been read.
            raw_body = request.read()
            try:
                request_body = json.loads(raw_body) if raw_body else None
            except ValueError:
                request_body = None
            self._tracker.record_request(
                monotonic_time=time.monotonic(),
                method=str(request.method),
                url=str(request.url),
                headers=dict(request.headers),
                body=request_body,
                raw_body=raw_body,
                header_values=_header_values(request.headers),
            )
            idx = call_count[0]
            call_count[0] += 1

            if idx < len(response_queue):
                r = response_queue[idx]
                # Genuine transport failure for this queued entry: the
                # request reached the server, which dropped the connection
                # without answering, as Go's runner does by closing the
                # hijacked connection. A lost response, not a failure to
                # connect: SPEC section 13 probes after the one and not the
                # other. The request is already recorded above, so
                # requestCount is correct.
                if r.get("networkError"):
                    raise httpx.RemoteProtocolError("simulated network error: server disconnected without a response")
                # The mock holds the answer (read_your_writes.json's expiry
                # case): respx answers in-process, so no client timeout runs.
                if r.get("delay"):
                    time.sleep(r["delay"] / 1000)
                body = (
                    json.dumps(_normalize_body(r["body"], r.get("status"))).encode()
                    if r.get("body") is not None
                    else b""
                )
                headers = {"Content-Type": "application/json"}
                # Resolved at serve time: a `{{httpdate+Ns}}` value is
                # relative to NOW, not to when the fixture was loaded.
                headers.update(
                    {
                        k: resolve_header_value(v, time.time(), self.foreign_origin)
                        for k, v in r.get("headers", {}).items()
                    }
                )
                return httpx.Response(r["status"], content=body, headers=headers)
            elif paginates:
                return httpx.Response(200, content=b"[]", headers={"Content-Type": "application/json"})
            else:
                return httpx.Response(
                    500, content=b'{"error":"No more mock responses"}', headers={"Content-Type": "application/json"}
                )

        def foreign_side_effect(request: httpx.Request) -> httpx.Response:
            self.foreign_count += 1
            return side_effect(request)

        # A single method-agnostic queue on the active client's origin
        # (derived from configOverrides.baseUrl when present): every hop of
        # a scenario — reads before writes, redirects resolved onto the same
        # host — is served in sequence, while a misroute to a different host
        # fails instead of consuming a queued response. Path fidelity is
        # enforced by the implicit invariants in _verify_assertions.
        respx.route(url__regex=rf"{re.escape(origin)}/.*").mock(side_effect=side_effect)
        # The foreign origin (`{{foreignOrigin}}`) shares that queue and the
        # recording, and only adds that it was reached. Unrouted, a request
        # there would be respx's unmatched-request error, which a walk that
        # wrongly followed a foreign link could pass as an ordinary error.
        respx.route(url__regex=rf"{re.escape(self.foreign_origin)}/.*").mock(side_effect=foreign_side_effect)
        # Every other listed development host shares the queue and the
        # recording too, at any port, so a request the SDK wrongly sends to
        # one is counted (requestCount, urlOrigin) rather than dying as an
        # unmatched-request error that a refusal case would also accept.
        # The API origin's own host is left out: a request to it on another
        # scheme or port must stay unmatched, so a case on a listed base still
        # pins the origin the SDK dialed.
        api_host = httpx.URL(origin).host
        for host in (self._test.get("configOverrides") or {}).get("developmentHttpHosts", []):
            if host.lower() == api_host:
                continue
            respx.route(url__regex=rf"^https?://{re.escape(host.lower())}(:\d+)?/.*").mock(side_effect=side_effect)

    def _api_origin(self) -> str:
        """The active client's origin in httpx's canonical request-URL form."""
        # Normalized (see case_origin) so a mixed-case or explicit-default-port
        # baseUrl still matches the mock route.
        return case_origin(self._test.get("configOverrides"))

    def _auto_paginates(self) -> bool:
        return any('rel="next"' in (r.get("headers", {}).get("Link", "")) for r in self._test.get("mockResponses", []))

    def _request_at(self, index: int) -> dict | None:
        """Return the captured request at index (0-based; negative counts from end), or None if out of range."""
        requests = self._tracker.requests
        n = len(requests)
        if n == 0:
            return None
        if index < 0:
            index += n
        if index < 0 or index >= n:
            return None
        return requests[index]

    def _request_headers_at(self, index: int) -> dict | None:
        """Return captured headers at index (0-based; negative counts from end), or None if out of range."""
        request = self._request_at(index)
        return request["headers"] if request is not None else None

    def _verify_assertions(self, *, result: Any, error: Exception | None) -> TestResult:
        failures: list[str] = []

        # Implicit invariants: the mock route is origin-wide, so a misroute
        # to a different path on the same origin would silently consume the
        # queue. For DownloadURL, hop 1 must hit the test case path exactly;
        # for every other operation with a path and no requestPath assertion
        # on request 0, the first request must contain the pathParams-
        # substituted fixture path.
        if self._test["operation"] == "DownloadURL" and self._tracker.requests:
            expected_path = self._test["path"]
            actual_path = urlparse(self._tracker.requests[0]["url"]).path
            if actual_path != expected_path:
                failures.append(f"DownloadURL hop 1 expected path {expected_path!r}, got {actual_path!r}")

        # A fixture that pins request 0's path explicitly has already said
        # something stricter than this backstop can, and the two disagree for a
        # composite whose first request is a constituent read rather than the
        # operation the fixture is named for (CommentsCreateWithMentions reads
        # the mentioned people before it posts). The exemption is keyed on
        # request 0 specifically, not on "the fixture asserts some path
        # somewhere": todos_write.json pins index 1 alone, and a broader gate
        # would quietly stop checking its leading GET.
        def _pins_request_zero(assertion: dict) -> bool:
            if assertion.get("type") != "requestPath":
                return False
            index = assertion.get("index", 0)
            if not isinstance(index, int) or isinstance(index, bool):
                return False
            # A negative index counts from the end, as _request_at resolves it,
            # so "-2" on a two-request case IS request 0 and exempts it. The
            # other runners resolve it; reading the literal would not.
            return (index + self._tracker.request_count if index < 0 else index) == 0

        pins_first_path = any(_pins_request_zero(a) for a in self._test.get("assertions", []))
        if (
            self._test["operation"] != "DownloadURL"
            and not pins_first_path
            and self._test.get("path")
            and self._tracker.request_count > self.own_first
        ):
            expected_path = self._test["path"]
            for key, value in self._test.get("pathParams", {}).items():
                expected_path = expected_path.replace(f"{{{key}}}", str(value))
            own = self._request_at(self.own_first)
            actual_path = urlparse(own["url"]).path if own is not None else ""
            if own is not None and expected_path not in actual_path:
                failures.append(f"Expected first request path to contain {expected_path!r}, got {actual_path!r}")

        # Implicit method invariant: the mock queue is method-agnostic, so a
        # wrong-verb request (e.g. a PUT regressing to POST) would consume a
        # queued response silently. When the fixture declares a method and
        # carries no explicit requestMethod assertions, the first request
        # must use the fixture method.
        has_method_assertions = any(a.get("type") == "requestMethod" for a in self._test.get("assertions", []))
        if self._test.get("method") and not has_method_assertions and self._tracker.request_count > self.own_first:
            expected_method = self._test["method"].upper()
            actual_method = self._tracker.requests[self.own_first]["method"].upper()
            if actual_method != expected_method:
                failures.append(f"Expected first request method {expected_method!r}, got {actual_method!r}")

        for assertion in self._test.get("assertions", []):
            match assertion["type"]:
                case "requestCount":
                    # The Python SDK auto-paginates list operations, so a
                    # fixture that counts first-page requests only is
                    # inapplicable — but ONLY its count is. The rest of the
                    # case still runs. See request_count_applies (#573).
                    if not request_count_applies(self._test.get("tags", [])):
                        continue
                    failure = check_request_count(self._tracker.request_count, assertion["expected"])
                    if failure is not None:
                        failures.append(failure)

                case "delayBetweenRequests":
                    # Not all gaps are retry gaps — the download flow's final
                    # gap is the redirect hop to the signed URL, which is
                    # deliberately un-delayed — so those fixtures name a gap
                    # with an index. See check_delay_gaps for the contract.
                    #
                    # An absent or zero `min` still asserts that the gap EXISTS,
                    # so it must not be truthiness-gated: `if min_delay:` skips
                    # `min: 0` entirely, degrading the assertion to nothing —
                    # the very false-green class this check exists to kill.
                    failure = check_delay_gaps(
                        self._tracker.delays_between_requests,
                        assertion.get("min"),
                        assertion.get("index"),
                        self._tracker.request_count,
                    )
                    if failure:
                        failures.append(failure)

                case "noError":
                    if error:
                        failures.append(f"Expected no error, got: {type(error).__name__}: {error}")

                # The inverse of noError, and deliberately code-agnostic. See
                # error_raised_failure for the contract and for why the branch
                # lives there rather than inline: no committed fixture can reach
                # its failing side, so it is unit-tested instead.
                case "errorRaised":
                    failure = error_raised_failure(error is not None)
                    if failure:
                        failures.append(failure)

                case "statusCode":
                    expected = assertion["expected"]
                    actual_status = getattr(error, "http_status", None) if error else None
                    if actual_status is not None:
                        if actual_status != expected:
                            failures.append(f"Expected status {expected}, got {actual_status}")
                    elif error and expected >= 400:
                        failures.append(f"Expected status {expected}, got error: {type(error).__name__}: {error}")
                    elif error and expected < 400:
                        failures.append(
                            f"Expected success status {expected}, got error: {type(error).__name__}: {error}"
                        )
                    elif not error and expected >= 400:
                        failures.append(f"Expected error with status {expected}, but operation succeeded")

                case "responseBody":
                    path = assertion.get("path", "")
                    expected = assertion["expected"]
                    actual = _dig_path(result, path)
                    if actual != expected:
                        failures.append(f"Expected {path} to be {expected!r}, got {actual!r}")

                case "errorType":
                    expected_type = assertion["expected"]
                    if not error:
                        failures.append(f"Expected error type {expected_type!r}, but got no error")
                        continue
                    # A composite's identity is its CLASS, and it is classified
                    # here rather than read off `.code` -- the same split Go's
                    # runner makes, where `semanticErrorType` matches the
                    # sentinel with `errors.Is` and only a mapped `*Error`
                    # falls through to `.Code`. Reading `.code` for both made
                    # the SDK's public error code load-bearing for conformance
                    # in a way Go's never is, and SPEC section 6 declares that
                    # field a CLOSED enum of HTTP answers; none of these is one.
                    semantic = {
                        RecordingUnresolvedError: "recording_unresolved",
                        CampfireDiscoveryIncompleteError: "campfire_discovery_incomplete",
                        NoRecordingTypeError: "no_recording_type",
                        UnknownRecordingTypeError: "unknown_recording_type",
                        BucketMismatchError: "bucket_mismatch",
                        FilingRefusedError: "filing_refused",
                        FilingMayHaveStartedError: "filing_may_have_started",
                        FilingFailedError: "filing_failed",
                        FilingUnsettledError: "filing_unsettled",
                        # SPEC section 13: a require read not confirmed fresh.
                        # The class is the identity; its code stays `api_error`.
                        NotConfirmedError: "not_confirmed",
                        # SPEC section 13: a keyed create's refusal whose
                        # outcome is unknown. Its code stays `api_error`.
                        OutcomeUnknownError: "outcome_unknown",
                    }
                    # Derived from the enum, not transcribed from it: the
                    # hand-written list had 8 of its 10 members, so a fixture
                    # asserting `ambiguous` or `limit_exceeded` would have been
                    # reported as an unknown conformance type here while the Go
                    # runner -- which keeps no whitelist at all -- passed it.
                    canonical = {member.value for member in ErrorCode}
                    actual_type = None
                    for error_class, identity in semantic.items():
                        if isinstance(error, error_class):
                            actual_type = identity
                            break
                    if actual_type is None:
                        actual_type = getattr(error, "code", None)
                    if expected_type not in semantic.values() and expected_type not in canonical:
                        failures.append(f"Unknown conformance error type {expected_type!r}")
                    elif actual_type is None:
                        failures.append(
                            f"Expected error type {expected_type!r}, but {type(error).__name__} is neither a "
                            f"composite identity nor carries a code: {error}"
                        )
                    elif actual_type != expected_type:
                        failures.append(f"Expected error type {expected_type!r}, got {actual_type!r}")

                case "requestPath":
                    expected = assertion["expected"]
                    idx = assertion.get("index", 0)
                    request = self._request_at(idx)
                    if request is None:
                        failures.append(
                            f"Expected request path {expected!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    else:
                        actual_path = urlparse(request["url"]).path
                        if actual_path != expected:
                            failures.append(
                                f"Expected request path {expected!r} on request index {idx}, got {actual_path!r}"
                            )

                case "requestQueryAbsent":
                    message = check_request_query_absent(
                        [parse_qs(urlparse(r["url"]).query, keep_blank_values=True) for r in self._tracker.requests],
                        assertion["path"],
                        assertion.get("index", 0),
                    )
                    if message:
                        failures.append(message)

                case "foreignRequestCount":
                    message = check_foreign_request_count(
                        self.foreign_count, assertion.get("expected"), assertion.get("max")
                    )
                    if message:
                        failures.append(message)

                case "requestQueryParam":
                    name = assertion["path"]
                    idx = assertion.get("index", 0)
                    request = self._request_at(idx)
                    if request is None:
                        failures.append(
                            f"Expected query parameter {name!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    else:
                        message = check_query_param(urlparse(request["url"]).query, name, assertion.get("expected"))
                        if message is not None:
                            failures.append(f"{message} on request index {idx}")

                case "requestMethod":
                    expected = assertion["expected"]
                    idx = assertion.get("index", 0)
                    request = self._request_at(idx)
                    if request is None:
                        failures.append(
                            f"Expected request method {expected!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    elif request["method"] != expected:
                        failures.append(
                            f"Expected request method {expected!r} on request index {idx}, got {request['method']!r}"
                        )

                case "requestBody":
                    # `path` names one key; absent, `expected` is the WHOLE
                    # body, compared exactly, so a key the SDK added fails
                    # rather than slipping past.
                    body_path = assertion.get("path")
                    expected = assertion["expected"]
                    idx = assertion.get("index", 0)
                    what = "request body" if body_path is None else f"request body {body_path}"
                    request = self._request_at(idx)
                    if request is None:
                        failures.append(
                            f"Expected {what} = {expected!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    elif request["body"] is None:
                        failures.append(
                            f"Expected {what} = {expected!r} on request index {idx}, but the request had no JSON body"
                        )
                    elif body_path is None:
                        if not _json_equal(expected, request["body"]):
                            failures.append(
                                f"Expected request body on request index {idx} to equal {expected!r} exactly, got {request['body']!r}"
                            )
                    else:
                        actual = _dig_body(request["body"], body_path)
                        if actual is _MISSING:
                            failures.append(
                                f"Expected request body {body_path} = {expected!r} on request index {idx}, but the key is absent"
                            )
                        elif not _json_equal(expected, actual):
                            failures.append(
                                f"Expected request body {body_path} = {expected!r} on request index {idx}, got {actual!r}"
                            )

                case "requestBodyRaw":
                    idx = assertion.get("index", 0)
                    request = self._request_at(idx)
                    try:
                        expected_bytes = _expected_raw_body(assertion)
                    except ValueError as e:
                        failures.append(f"requestBodyRaw on request index {idx}: {e}")
                        continue
                    if request is None:
                        failures.append(
                            f"Expected raw request body {expected_bytes!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    elif request["raw_body"] != expected_bytes:
                        failures.append(
                            f"Expected raw request body {expected_bytes!r} on request index {idx}, got {request['raw_body']!r}"
                        )

                case "requestHeaderValue":
                    header_name = assertion["path"]
                    expected = assertion["expected"]
                    idx = assertion.get("index", 0)
                    request = self._request_at(idx)
                    if request is None:
                        failures.append(
                            f"Expected header {header_name}: {expected!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    else:
                        values = request["header_values"].get(header_name.lower())
                        if not values:
                            failures.append(
                                f"Expected header {header_name}: {expected!r} on request index {idx}, but it was missing"
                            )
                        elif len(values) > 1:
                            failures.append(
                                f"Expected header {header_name}: {expected!r} once on request index {idx}, but it was sent {len(values)} times: {values!r}"
                            )
                        elif values[0] != expected:
                            failures.append(
                                f"Expected header {header_name}: {expected!r} on request index {idx}, got {values[0]!r}"
                            )

                case "requestBodyAbsent":
                    body_path = assertion["path"]
                    idx = assertion.get("index", 0)
                    request = self._request_at(idx)
                    if request is None:
                        failures.append(
                            f"Expected request body {body_path} absent on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    elif request["body"] is not None:
                        actual = _dig_body(request["body"], body_path)
                        if actual is not _MISSING:
                            failures.append(
                                f"Expected request body {body_path} absent on request index {idx}, got {actual!r}"
                            )

                case "errorCode":
                    expected = assertion["expected"]
                    if not error:
                        failures.append(f"Expected error code {expected!r}, but got no error")
                    elif not hasattr(error, "code"):
                        failures.append(
                            f"Expected error code {expected!r}, but error {type(error).__name__} has no code attribute"
                        )
                    elif (actual_code := _conformance_code(error)) != expected:
                        failures.append(f"Expected error code {expected!r}, got {actual_code!r}")

                case "errorMessage":
                    expected = assertion["expected"]
                    if not error:
                        failures.append(f"Expected error message containing {expected!r}, but got no error")
                    elif expected not in str(error):
                        failures.append(f"Expected error message containing {expected!r}, got {str(error)!r}")

                case "errorField":
                    field_path = assertion["path"]
                    expected = assertion["expected"]
                    if not error:
                        failures.append(f"Expected error field {field_path}, but got no error")
                        continue
                    actual = _get_error_field(error, field_path)
                    if actual != expected:
                        failures.append(f"Expected error.{field_path} = {expected!r}, got {actual!r}")

                case "headerInjected":
                    header_name = assertion["path"]
                    expected = assertion["expected"]
                    idx = assertion.get("index", 0)
                    headers = self._request_headers_at(idx)
                    if headers is None:
                        failures.append(
                            f"Expected header {header_name}={expected!r} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    else:
                        actual = headers.get(header_name.lower())
                        if actual != expected:
                            failures.append(
                                f"Expected header {header_name}={expected!r} on request index {idx}, got {actual!r}"
                            )

                case "requestHeaderSame":
                    idx = assertion.get("index", 0)
                    other = assertion["otherIndex"]
                    first = self._request_at(idx)
                    second = self._request_at(other)
                    failure = check_request_header_same(
                        first["header_values"] if first is not None else None,
                        second["header_values"] if second is not None else None,
                        assertion["path"],
                        idx,
                        other,
                        assertion["expected"],
                    )
                    if failure is not None:
                        failures.append(failure)

                case "headerPresent":
                    header_name = assertion["path"]
                    idx = assertion.get("index", 0)
                    headers = self._request_headers_at(idx)
                    if headers is None:
                        failures.append(
                            f"Expected header {header_name} on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    else:
                        actual = headers.get(header_name.lower())
                        if not actual:
                            failures.append(
                                f"Expected header {header_name} on request index {idx}, but it was empty or missing"
                            )

                case "headerAbsent":
                    header_name = assertion["path"]
                    idx = assertion.get("index", 0)
                    headers = self._request_headers_at(idx)
                    if headers is None:
                        failures.append(
                            f"Expected header {header_name} absent on request index {idx}, but only {self._tracker.request_count} requests were recorded"
                        )
                    else:
                        actual = headers.get(header_name.lower())
                        if actual:
                            failures.append(
                                f"Expected header {header_name} absent on request index {idx}, got {actual!r}"
                            )

                case "requestScheme":
                    expected = assertion["expected"]
                    if expected == "https" and not error:
                        failures.append("Expected HTTPS enforcement error, but request succeeded")

                case "urlOrigin":
                    message = check_url_origin(
                        self._test.get("tags", []),
                        assertion["expected"],
                        self._tracker.request_count,
                        error is not None,
                    )
                    if message:
                        failures.append(message)

                case "responseMeta":
                    field_path = assertion["path"]
                    expected = assertion["expected"]
                    actual = None
                    if hasattr(result, "meta"):
                        # Convert camelCase field names to snake_case for Python attrs
                        snake_field = re.sub(r"([a-z])([A-Z])", r"\1_\2", field_path).lower()
                        actual = getattr(result.meta, snake_field, None)
                    elif isinstance(result, dict):
                        # Mirrors the Ruby runner's Hash fallback. A dispatch arm
                        # that reduces a ListResult to a flat summary dict (see
                        # _summarize_projects) has no `.meta` left to read, so it
                        # carries the meta fields as top-level keys under their
                        # JSON names. A lookup, not a truthiness test: an `or`
                        # chain would read a present False (`truncated`) as a
                        # miss.
                        actual = result.get(field_path)
                    if actual != expected:
                        failures.append(f"Expected responseMeta.{field_path} = {expected!r}, got {actual!r}")

                case unknown:
                    failures.append(f"Unknown assertion type: {unknown}")

        if failures:
            return TestResult(self._test["name"], False, "; ".join(failures))
        return TestResult(self._test["name"], True)


def _dig_path(obj: Any, path: str) -> Any:
    if not path:
        return obj
    for key in path.split("."):
        if obj is None:
            return None
        if isinstance(obj, dict):
            obj = obj.get(key)
        elif isinstance(obj, list):
            try:
                obj = obj[int(key)]
            except (ValueError, IndexError):
                return None
        else:
            obj = getattr(obj, key, None)
    return obj


def _json_equal(expected: Any, actual: Any) -> bool:
    """Equality at the JSON level, not Python's: `False == 0` and `True == 1` in
    Python, so native comparison lets a body that sent `0` where the fixture says
    `false` pass. The other runners reject that wire-type mismatch; so does this."""
    if isinstance(expected, bool) or isinstance(actual, bool):
        return isinstance(expected, bool) and isinstance(actual, bool) and expected is actual
    if isinstance(expected, dict) and isinstance(actual, dict):
        return expected.keys() == actual.keys() and all(_json_equal(v, actual[k]) for k, v in expected.items())
    if isinstance(expected, list) and isinstance(actual, list):
        return len(expected) == len(actual) and all(_json_equal(e, a) for e, a in zip(expected, actual))
    if isinstance(expected, (dict, list)) or isinstance(actual, (dict, list)):
        return False
    return expected == actual


def _header_values(headers: httpx.Headers) -> dict[str, list[str]]:
    """Every value of each header, keyed by lowercase name, in sent order."""
    values: dict[str, list[str]] = {}
    for name, value in headers.multi_items():
        values.setdefault(name.lower(), []).append(value)
    return values


def _expected_raw_body(assertion: dict) -> bytes:
    """A requestBodyRaw assertion's expected bytes: `expected` decoded per
    `encoding` (utf8, the default, or standard base64)."""
    expected = assertion["expected"]
    encoding = assertion.get("encoding", "utf8")
    if encoding == "utf8":
        return expected.encode("utf-8")
    if encoding == "base64":
        try:
            return base64.b64decode(expected, validate=True)
        except (binascii.Error, ValueError) as e:
            raise ValueError(f"expected is not valid base64: {e}") from e
    raise ValueError(f"unknown encoding {encoding!r}")


def _dig_body(obj: Any, path: str) -> Any:
    """Dig a dot-notation path into a JSON body; _MISSING when any key is absent."""
    for key in path.split("."):
        if isinstance(obj, dict):
            if key not in obj:
                return _MISSING
            obj = obj[key]
        elif isinstance(obj, list):
            try:
                obj = obj[int(key)]
            except (ValueError, IndexError):
                return _MISSING
        else:
            return _MISSING
    return obj


def _get_error_field(error: Exception, field_path: str) -> Any:
    match field_path:
        case "httpStatus":
            return getattr(error, "http_status", None)
        case "retryable":
            return getattr(error, "retryable", None)
        case "requestId":
            return getattr(error, "request_id", None)
        case "retryAfter":
            return getattr(error, "retry_after", None)
        case "code":
            return getattr(error, "code", None)
        case "message":
            return str(error)
        case "hint":
            return getattr(error, "hint", None)
        case "idempotencyKey":
            return getattr(error, "idempotency_key", None)
        case "confirmationPeople.0.id":
            people = getattr(error, "people", None)
            return people[0]["id"] if people else None
        case "contentVersion":
            return getattr(error, "content_version", None)
        case _:
            return None


class ConformanceRunner:
    # Only what the SDK has no capability for. Every other case in every fixture
    # runs here; a skip added needs a matching entry in spec/zero-skip-roster.yml or
    # `make check-fixture-execution` fails (SPEC section 19).
    SKIP_REASONS: dict[str, str] = {
        "A fresh tokened read is stored and revalidated": "no ETag store (SPEC section 17): the control for a stale read not stored has nothing to store into.",
    }
    SKIPS: set[str] = set(SKIP_REASONS)

    def __init__(self, tests_dir: str):
        self._tests_dir = Path(tests_dir)
        self._tracker = TestTracker()

    def _mapper_for_test(self, test_case: dict) -> tuple[Any, Client | None]:
        """A mapper over a client built for THIS case, as the Go runner does.

        One client per case, not one per run. A client is not stateless: the
        RecordingsSummarize composite caches Campfire discovery on it for ten
        minutes (SPEC section 18, Appendix F), so a shared client would let one
        case's project read answer the next case's and turn a fixture's
        requestCount into a function of file order.

        The client comes back with the mapper so the caller can close it: one
        per case means 274 connection pools over a run, and leaving them to the
        garbage collector is how a suite starts emitting ResourceWarnings.
        """
        overrides = test_case.get("configOverrides") or {}
        try:
            config_opts: dict[str, Any] = {"base_url": overrides.get("baseUrl", "https://3.basecampapi.com")}
            # maxRetries has to be read here or a case overriding ONLY the retry
            # cap silently gets the default client and passes while testing
            # nothing.
            for key, option in (
                ("maxPages", "max_pages"),
                ("maxRetries", "max_retries"),
                ("developmentHttpHosts", "development_http_hosts"),
            ):
                if key in overrides:
                    config_opts[option] = overrides[key]
            if "webOrigins" in overrides:
                foreign = foreign_origin_for(case_origin(overrides))
                config_opts["web_origins"] = [
                    o.replace(_FOREIGN_ORIGIN_TOKEN, foreign) for o in overrides["webOrigins"]
                ]
            config = Config(**config_opts)
            # The probe transport only where a case carries requestOptions, so
            # every other case still runs the SDK's default transport.
            transport = ProbeTransport() if "requestOptions" in test_case else None
            client = Client(config=config, access_token="conformance-test-token", transport=transport)
            return OperationMapper(client.for_account("999")), client
        except Exception as e:
            return ErrorMapper(e), None

    def run(self) -> int:
        # Case census (#602) — see count_non_live_cases. Taken up front, by its
        # own walk, so a fixture tree this runner's glob cannot see is reported
        # before the run rather than inferred from a short count afterwards.
        try:
            expected_cases = count_non_live_cases(self._tests_dir)
        except RuntimeError as e:
            print(f"Error taking fixture census: {e}", file=sys.stderr)
            return 1

        # No early return on an empty glob. The census walks recursively and
        # this glob does not, so "the census found fixtures but this runner
        # globbed none" is exactly the nested-fixture under-count the census
        # exists to reject — and returning success here would step over the
        # comparison that rejects it. Falling through runs zero cases and lets
        # the count check fail, which is the correct answer.
        files = sorted(self._tests_dir.glob("*.json"))
        if not files:
            print(f"No test files found in {self._tests_dir}")

        passed = 0
        failed = 0
        skipped = 0
        # Recorded from the same branch that increments `skipped`, so the
        # manifest cannot claim a different set than the run took.
        excluded: list[tuple[str, str, str]] = []

        for file in files:
            # UTF-8 regardless of process locale (LC_ALL=C would otherwise read
            # as US-ASCII whenever UTF-8 mode is off)
            tests = json.loads(file.read_text(encoding="utf-8"))
            # Live tests are TS-only (canonical wire-capturer); filter them out
            # before mock dispatch so unresolved ${PROJECT_ID} fixtures and
            # live-only operations don't surface here.
            tests = [t for t in tests if is_mock_mode(t.get("mode"))]
            if not tests:
                continue

            print(f"\n=== {file.name} ===")

            for test_case in tests:
                name = test_case["name"]

                if name in self.SKIPS:
                    skipped += 1
                    reason = self.SKIP_REASONS.get(name, "Python SDK behavior differs")
                    excluded.append((file.name, name, reason))
                    print(f"  SKIP: {name} ({reason})")
                    continue

                mapper, client = self._mapper_for_test(test_case)
                try:
                    result = TestRunner(test_case, self._tracker, mapper).run()
                finally:
                    if client is not None:
                        client.close()

                if result.passed:
                    passed += 1
                    print(f"  PASS: {result.name}")
                else:
                    failed += 1
                    print(f"  FAIL: {result.name}")
                    print(f"        {result.message}")

        print(f"\n{'=' * 40}")
        print(
            f"Results: {passed} passed, {failed} failed, {skipped} skipped "
            f"(fixtures declare {expected_cases} non-live case(s))"
        )

        count_failure = case_count_failure(passed + failed + skipped, expected_cases)
        if count_failure is not None:
            print(f"\nFAIL: {count_failure}", file=sys.stderr)

        # Written even when the run failed: a failing runner still has a
        # truthful exclusion set, and a missing manifest reads to the gate as
        # "this runner did not report", turning one failure into two.
        manifest_failure = None
        try:
            write_execution_manifest("python", expected_cases, passed + failed, excluded)
        except (RuntimeError, OSError) as e:
            manifest_failure = e
            print(f"\nFAIL: could not write execution manifest: {e}", file=sys.stderr)

        return 1 if failed > 0 or count_failure is not None or manifest_failure else 0


if __name__ == "__main__":
    tests_dir = str(Path(__file__).parent.parent.parent / "tests")
    runner = ConformanceRunner(tests_dir)
    sys.exit(runner.run())
