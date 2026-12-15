"""Tests for the merged upcoming schedule composites (sync + async).

``upcoming_merged`` and ``my_upcoming_schedule_merged`` (SPEC.md section 18,
"Merged Upcoming Schedule") make one generated read and merge its entries and
recurring occurrences in bc3's upcoming-first order
(``Recording::Scheduled#upcoming_first_key``). The merge-order body is the
shared conformance fixture's, read from disk, so the native tests and every
runner order the same data.
"""

from __future__ import annotations

import copy
import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ApiError, NotFoundError, UsageError
from basecamp.hooks import BasecampHooks, OperationInfo
from basecamp.request_options import RequestOptions

UPCOMING_PATH = "/12345/reports/schedules/upcoming.json"
UPCOMING_URL = f"https://3.basecampapi.com{UPCOMING_PATH}"
MY_UPCOMING_PATH = "/12345/my/schedules/upcoming.json"
MY_UPCOMING_URL = f"https://3.basecampapi.com{MY_UPCOMING_PATH}"
WINDOW = {"window_starts_on": "2026-06-01", "window_ends_on": "2026-06-30"}

_CASES = json.loads(
    (Path(__file__).resolve().parents[3] / "conformance" / "tests" / "upcoming_schedule_merged.json").read_text(
        encoding="utf-8"
    )
)
MERGE_BODY = _CASES[0]["mockResponses"][0]["body"]
MERGE_ORDER = "60/3,700/10,500/6,250/7,300/4,500/8,150/9,200/5,100/1,50/2"
ZONE_CASE = next(c for c in _CASES if c["name"].startswith("upcoming-merged-time-zone:"))
ZONE_BODY = ZONE_CASE["mockResponses"][0]["body"]
ZONE_ORDER = "10/1,11/2,4/4,5/5,12/3,13/6"
ZONE_ORDER_UTC = "10/1,12/3,13/6,11/2,5/5,4/4"


def _order(result: dict) -> str:
    return ",".join(f"{e['id']}/{e['comments_count']}" for e in result["schedule_entries"])


_PARENT = {"id": 2, "title": "Schedule"}


def _entry(id: int, starts_at: str, tag: int) -> dict:
    return {"id": id, "starts_at": starts_at, "comments_count": tag, "parent": _PARENT}


def _envelope(entries=(), occurrences=(), assignables=()) -> dict:
    return {
        "schedule_entries": list(entries),
        "recurring_schedule_entry_occurrences": list(occurrences),
        "assignables": list(assignables),
    }


def _account(hooks=None):
    return Client(access_token="test-token", hooks=hooks).for_account("12345")


class TestSyncUpcomingMerged:
    @respx.mock
    def test_merges_entries_and_occurrences_in_upcoming_first_order(self):
        body = copy.deepcopy(MERGE_BODY)
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        result = _account().reports.upcoming_merged(**WINDOW)

        assert route.call_count == 1
        request = route.calls.last.request
        assert request.url.path == UPCOMING_PATH
        assert dict(request.url.params) == WINDOW
        assert set(result) == {"schedule_entries", "assignables"}
        assert _order(result) == MERGE_ORDER
        assert len(result["schedule_entries"]) == 10
        # Assignables are the read's own, untouched and in wire order.
        assert result["assignables"] == body["assignables"]
        assert [a["id"] for a in result["assignables"]] == [9002, 9001]
        # Each element is the decoded dict itself, unmodified.
        assert result["schedule_entries"][0] == body["schedule_entries"][2]

    @respx.mock
    def test_my_upcoming_schedule_merged_reads_the_persons_own_schedule(self):
        body = _CASES[1]["mockResponses"][0]["body"]
        route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        result = _account().reports.my_upcoming_schedule_merged(**WINDOW)

        assert route.call_count == 1
        request = route.calls.last.request
        assert request.url.path == MY_UPCOMING_PATH
        assert dict(request.url.params) == WINDOW
        # Two occurrences of one entry share its id; nothing is deduplicated.
        assert _order(result) == "800/1,800/2"
        assert result["assignables"] == []

    @respx.mock
    def test_an_offset_timestamp_before_the_window_in_utc_sorts_after(self):
        # 00:30+02:00 on the window's first day is 22:30 UTC the day before.
        body = _envelope(
            entries=[_entry(1, "2026-06-01T00:30:00+02:00", 1), _entry(2, "2026-06-02", 2)],
            occurrences=[_entry(3, "2026-05-31T23:30:00-02:00", 3)],  # 06-01 01:30 UTC
        )
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        assert _order(_account().reports.upcoming_merged(**WINDOW)) == "3/3,2/2,1/1"

    @respx.mock
    def test_ties_break_on_id_then_position_entries_first(self):
        body = _envelope(
            entries=[_entry(9, "2026-06-05T10:00:00Z", 1), _entry(5, "2026-06-05T10:00:00Z", 2)],
            occurrences=[_entry(5, "2026-06-05T12:00:00+02:00", 3), _entry(5, "2026-06-05", 4)],
        )
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        # 06-05 (midnight UTC) first; then the 10:00Z instant, id 5 before 9, and
        # the two id-5 elements at that instant in read order, entry first.
        assert _order(_account().reports.upcoming_merged(**WINDOW)) == "5/4,5/2,5/3,9/1"

    @pytest.mark.parametrize("bad", ["June 1, 2026", "20260601", "2026-02-30", "2026-06-01\n", "2026-6-01", "", None])
    @respx.mock
    def test_a_window_start_that_is_not_a_calendar_date_is_usage_before_any_request(self, bad):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        my_route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        account = _account()

        with pytest.raises(UsageError) as raised:
            account.reports.upcoming_merged(window_starts_on=bad, window_ends_on="2026-06-30")
        assert raised.value.code == "usage"
        with pytest.raises(UsageError):
            account.reports.my_upcoming_schedule_merged(window_starts_on=bad, window_ends_on="2026-06-30")
        assert route.call_count == 0
        assert my_route.call_count == 0

    @respx.mock
    def test_the_window_end_is_the_servers_to_judge(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))

        result = _account().reports.upcoming_merged(window_starts_on="2026-06-01", window_ends_on="whenever")

        assert route.calls.last.request.url.params["window_ends_on"] == "whenever"
        assert result == {"schedule_entries": [], "assignables": []}

    @respx.mock
    def test_the_reads_error_is_the_composites_error(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(404, json={"error": "Not found"}))

        with pytest.raises(NotFoundError):
            _account().reports.upcoming_merged(**WINDOW)
        assert route.call_count == 1

    @pytest.mark.parametrize("starts_at", ["soon", "2026-06-31", 20260601, None])
    @respx.mock
    def test_an_unparseable_starts_at_is_a_decode_error(self, starts_at):
        body = _envelope(entries=[_entry(1, "2026-06-02", 1)], occurrences=[_entry(2, starts_at, 2)])
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        with pytest.raises(ApiError):
            _account().reports.upcoming_merged(**WINDOW)
        assert route.call_count == 1

    @pytest.mark.parametrize("key", ["schedule_entries", "recurring_schedule_entry_occurrences", "assignables"])
    @pytest.mark.parametrize("missing", ["absent", "null", "object"])
    @respx.mock
    def test_a_missing_or_non_array_envelope_member_is_a_decode_error(self, key, missing):
        body = _envelope()
        if missing == "absent":
            del body[key]
        else:
            body[key] = None if missing == "null" else {}
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        with pytest.raises(ApiError):
            _account().reports.upcoming_merged(**WINDOW)

    @respx.mock
    def test_an_unparseable_starts_at_is_reported_bounded_and_unchained(self):
        body = _envelope(entries=[_entry(1, "x" * 5000, 1)])
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        with pytest.raises(ApiError) as raised:
            _account().reports.upcoming_merged(**WINDOW)
        assert len(str(raised.value).encode()) <= 1024
        assert raised.value.__cause__ is None
        assert raised.value.__suppress_context__

    @pytest.mark.parametrize("bad_id", ["7", True, None, 7.0])
    @respx.mock
    def test_a_non_integer_id_is_a_decode_error(self, bad_id):
        body = _envelope(entries=[{**_entry(1, "2026-06-02", 0), "id": bad_id}])
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        with pytest.raises(ApiError):
            _account().reports.upcoming_merged(**WINDOW)

    @respx.mock
    def test_request_options_reach_the_read_unchanged(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))

        _account().reports.upcoming_merged(**WINDOW, request_options=RequestOptions(headers={"X-Request-Tag": "t"}))

        request = route.calls.last.request
        assert request.headers["X-Request-Tag"] == "t"
        # A read-only composite keeps the caller's cache policy: no revalidation.
        assert "cache-control" not in request.headers

    @respx.mock
    def test_a_zoned_date_past_year_9999_follows_the_window_start(self):
        # 9999-12-31T23:30Z is 10000-01-01 in Tokyo, a date datetime cannot hold.
        body = {
            "schedule_entries": [
                {"id": 1, "starts_at": "9999-12-31T23:30:00Z", "comments_count": 1, "parent": _PARENT},
                {"id": 2, "starts_at": "9999-12-15T00:00:00Z", "comments_count": 2, "parent": _PARENT},
                {"id": 3, "starts_at": "9999-11-30T00:00:00Z", "comments_count": 3, "parent": _PARENT},
            ],
            "recurring_schedule_entry_occurrences": [],
            "assignables": [],
        }
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        merged = _account().reports.upcoming_merged(
            window_starts_on="9999-12-01", window_ends_on="9999-12-31", time_zone="Asia/Tokyo"
        )

        assert _order(merged) == "2/2,1/1,3/3"

    @respx.mock
    def test_a_time_zone_keys_started_before_and_all_day_midnight_in_that_zone(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=ZONE_BODY))
        account = _account()

        zoned = account.reports.upcoming_merged(**WINDOW, time_zone="America/Los_Angeles")
        utc = account.reports.upcoming_merged(**WINDOW)
        explicit_utc = account.reports.upcoming_merged(**WINDOW, time_zone="UTC")

        assert _order(zoned) == ZONE_ORDER
        assert _order(utc) == ZONE_ORDER_UTC
        assert _order(explicit_utc) == ZONE_ORDER_UTC
        # The zone goes on the read as time_zone, so bc3 bounds the window at
        # its midnights; with none the query is the window alone.
        assert [dict(call.request.url.params) for call in route.calls] == [
            {**WINDOW, "time_zone": "America/Los_Angeles"},
            WINDOW,
            {**WINDOW, "time_zone": "UTC"},
        ]

    @respx.mock
    def test_my_upcoming_schedule_merged_takes_the_zone_and_sends_it(self):
        route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=ZONE_BODY))

        result = _account().reports.my_upcoming_schedule_merged(**WINDOW, time_zone="America/Los_Angeles")

        assert _order(result) == ZONE_ORDER
        assert dict(route.calls.last.request.url.params) == {**WINDOW, "time_zone": "America/Los_Angeles"}

    @respx.mock
    def test_an_all_day_start_where_the_zone_skips_midnight_is_the_first_instant_that_exists(self):
        # Chile springs forward at 24:00 on 2026-09-05 (UTC-4 to UTC-3), so
        # 2026-09-06 has no 00:00 there; its first instant is 01:00-03 = 04:00Z.
        body = _envelope(
            entries=[_entry(1, "2026-09-06", 1), _entry(2, "2026-09-06T04:30:00Z", 2)],
            occurrences=[_entry(3, "2026-09-06T03:30:00Z", 3), _entry(4, "2026-09-06T04:00:00Z", 4)],
        )
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=body))

        result = _account().reports.upcoming_merged(
            window_starts_on="2026-09-05", window_ends_on="2026-09-30", time_zone="America/Santiago"
        )

        # 03:30Z is 23:30 on Sep 5 local, in the window; the all-day 09-06 ties
        # 04:00Z on the instant and wins on id.
        assert _order(result) == "3/3,1/1,4/4,2/2"

    @pytest.mark.parametrize("bad", ["Mars/Olympus_Mons", "", "America", "../etc/passwd", "a\x00b", 7])
    @respx.mock
    def test_a_zone_that_is_not_an_iana_name_is_usage_before_any_request(self, bad):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        my_route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        account = _account()

        with pytest.raises(UsageError) as raised:
            account.reports.upcoming_merged(**WINDOW, time_zone=bad)
        assert raised.value.code == "usage"
        with pytest.raises(UsageError):
            account.reports.my_upcoming_schedule_merged(**WINDOW, time_zone=bad)
        assert route.call_count == 0
        assert my_route.call_count == 0

    @respx.mock
    def test_hooks_see_the_generated_read_under_its_own_name(self):
        seen: list[str] = []

        class Recorder(BasecampHooks):
            def on_operation_start(self, info: OperationInfo) -> None:
                seen.append(info.operation)

        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        account = _account(hooks=Recorder())

        account.reports.upcoming_merged(**WINDOW)
        account.reports.my_upcoming_schedule_merged(**WINDOW)

        assert seen == ["upcoming", "get_my_upcoming_schedule"]


@pytest.mark.asyncio
class TestAsyncUpcomingMerged:
    @respx.mock
    async def test_merges_in_upcoming_first_order(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=MERGE_BODY))

        c = AsyncClient(access_token="test-token")
        result = await c.for_account("12345").reports.upcoming_merged(**WINDOW)
        await c.close()

        assert route.call_count == 1
        assert dict(route.calls.last.request.url.params) == WINDOW
        assert _order(result) == MERGE_ORDER
        assert [a["id"] for a in result["assignables"]] == [9002, 9001]

    @respx.mock
    async def test_my_upcoming_schedule_merged(self):
        route = respx.get(MY_UPCOMING_URL).mock(
            return_value=httpx.Response(200, json=_CASES[1]["mockResponses"][0]["body"])
        )

        c = AsyncClient(access_token="test-token")
        result = await c.for_account("12345").reports.my_upcoming_schedule_merged(
            **WINDOW, request_options=RequestOptions(headers={"X-Request-Tag": "t"})
        )
        await c.close()

        assert route.call_count == 1
        assert route.calls.last.request.headers["X-Request-Tag"] == "t"
        assert dict(route.calls.last.request.url.params) == WINDOW
        assert _order(result) == "800/1,800/2"

    @respx.mock
    async def test_a_bad_window_is_usage_before_any_request(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        my_route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))

        c = AsyncClient(access_token="test-token")
        with pytest.raises(UsageError):
            await c.for_account("12345").reports.upcoming_merged(
                window_starts_on="June 1, 2026", window_ends_on="2026-06-30"
            )
        with pytest.raises(UsageError):
            await c.for_account("12345").reports.my_upcoming_schedule_merged(
                window_starts_on="2026-02-30", window_ends_on="2026-06-30"
            )
        await c.close()

        assert route.call_count == 0
        assert my_route.call_count == 0

    @respx.mock
    async def test_a_time_zone_orders_in_that_zone_and_is_sent(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=ZONE_BODY))
        my_route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=ZONE_BODY))

        c = AsyncClient(access_token="test-token")
        account = c.for_account("12345")
        zoned = await account.reports.upcoming_merged(**WINDOW, time_zone="America/Los_Angeles")
        my_zoned = await account.reports.my_upcoming_schedule_merged(**WINDOW, time_zone="America/Los_Angeles")
        utc = await account.reports.upcoming_merged(**WINDOW)
        await c.close()

        assert _order(zoned) == ZONE_ORDER
        assert _order(my_zoned) == ZONE_ORDER
        assert _order(utc) == ZONE_ORDER_UTC
        assert [dict(call.request.url.params) for call in route.calls] == [
            {**WINDOW, "time_zone": "America/Los_Angeles"},
            WINDOW,
        ]
        assert dict(my_route.calls.last.request.url.params) == {**WINDOW, "time_zone": "America/Los_Angeles"}

    @respx.mock
    async def test_an_unknown_zone_is_usage_before_any_request(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))
        my_route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=_envelope()))

        c = AsyncClient(access_token="test-token")
        with pytest.raises(UsageError):
            await c.for_account("12345").reports.upcoming_merged(**WINDOW, time_zone="Mars/Olympus_Mons")
        with pytest.raises(UsageError):
            await c.for_account("12345").reports.my_upcoming_schedule_merged(**WINDOW, time_zone="Mars/Olympus_Mons")
        await c.close()

        assert route.call_count == 0
        assert my_route.call_count == 0

    @respx.mock
    async def test_the_reads_error_passes_through(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(404, json={"error": "Not found"}))

        c = AsyncClient(access_token="test-token")
        with pytest.raises(NotFoundError):
            await c.for_account("12345").reports.upcoming_merged(**WINDOW)
        await c.close()

        assert route.call_count == 1
