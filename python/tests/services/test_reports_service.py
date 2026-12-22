"""Tests for the upcoming-schedule report (sync + async).

`GetUpcomingSchedule` renders BC3's reduced calendar partials
(``app/views/api/schedules/calendar/``), not the per-resource ones. Until #635
the spec declared the shared ``ScheduleEntry`` and a half-modelled
``Assignable`` instead. Python is lenient — the generated method hands back the
parsed body verbatim — so nothing here would have thrown; what it would have
done is type a response that Swift could not decode at all.

The body is the shared fixture, which ``make check-fixture-coverage`` validates
against the generated schema. An invented body is how the mismatch survived six
SDKs, so these read the real one from disk.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ValidationError

UPCOMING_PATH = "/12345/reports/schedules/upcoming.json"
UPCOMING_URL = f"https://3.basecampapi.com{UPCOMING_PATH}"

FIXTURE = json.loads(
    (Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "schedules" / "upcoming.json").read_text(
        encoding="utf-8"
    )
)

EMPTY_ENVELOPE = {
    "schedule_entries": [],
    "recurring_schedule_entry_occurrences": [],
    "assignables": [],
}


def _assert_reduced_projection(result: dict) -> None:
    assert set(result) == {
        "schedule_entries",
        "recurring_schedule_entry_occurrences",
        "assignables",
    }

    entry = result["schedule_entries"][0]
    assert entry["summary"] == "Team Meeting"
    # Emitted only by the calendar partial, and the flag that separates the two
    # entry arrays: BC3 selects schedule_entries with recurrence_schedule IS
    # NULL and the occurrences with it NOT NULL.
    assert entry["recurring"] is False
    # Optional: a server without BC3 #14912 omits it.
    assert entry["highlighted"] is True
    # id + name only — the calendar partial writes
    # json.(recording.bucket, :id, :name), so there is no `type`.
    assert set(entry["bucket"]) == {"id", "name"}
    # The schedule the entry is filed under, id + title: what tells apart the
    # entries of a project's two schedules.
    assert entry["parent"] == {"id": 1069479338, "title": "Schedule"}

    occurrence = result["recurring_schedule_entry_occurrences"][0]
    assert occurrence["recurring"] is True
    assert occurrence["all_day"] is True
    assert occurrence["highlighted"] is False
    # An all-day entry reads back as a bare date, not a timestamp.
    assert occurrence["starts_at"] == "2026-06-08"

    todo, card = result["assignables"]
    # BC3 spells the item text `content`, never `title`.
    assert todo["content"] == "Ship the hardware"
    assert "title" not in todo
    # Lowercase short recordable name, unlike the CamelCase `type` other
    # recording projections carry.
    assert todo["type"] == "todo"
    assert todo["completion"]["creator"]["name"] == "Steve Marsh"
    # The partial's one conditional key: absent, not null.
    assert "completion" not in card
    assert card["starts_on"] is None
    # Non-to-dos get bucket_step_completions_path — a `_path` helper, no host.
    assert card["completion_url"] == "/999/buckets/2085958499/steps/1069479526/completions.json"


class TestSyncUpcomingSchedule:
    @respx.mock
    def test_returns_the_reduced_calendar_projection(self):
        route = respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=FIXTURE))

        c = Client(access_token="test-token")
        result = c.for_account("12345").reports.upcoming(window_starts_on="2026-06-01", window_ends_on="2026-06-30")
        c.close()

        assert route.called
        request = route.calls.last.request
        assert request.url.path == UPCOMING_PATH
        # Both bounds are required — BC3 reads them with params.require and
        # answers a bodiless 400 without them — so they always reach the wire.
        assert dict(request.url.params) == {
            "window_starts_on": "2026-06-01",
            "window_ends_on": "2026-06-30",
        }
        _assert_reduced_projection(result)

    @respx.mock
    def test_empty_window_is_three_empty_arrays(self):
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=EMPTY_ENVELOPE))

        c = Client(access_token="test-token")
        result = c.for_account("12345").reports.upcoming(window_starts_on="2026-01-01", window_ends_on="2026-01-31")
        c.close()

        assert result == EMPTY_ENVELOPE

    def test_both_window_bounds_are_required(self):
        c = Client(access_token="test-token")
        with pytest.raises(TypeError):
            c.for_account("12345").reports.upcoming(window_starts_on="2026-01-01")
        c.close()


class TestAsyncUpcomingSchedule:
    @respx.mock
    @pytest.mark.asyncio
    async def test_returns_the_reduced_calendar_projection(self):
        respx.get(UPCOMING_URL).mock(return_value=httpx.Response(200, json=FIXTURE))

        c = AsyncClient(access_token="test-token")
        result = await c.for_account("12345").reports.upcoming(
            window_starts_on="2026-06-01", window_ends_on="2026-06-30"
        )
        await c.close()

        _assert_reduced_projection(result)


MY_UPCOMING_PATH = "/12345/my/schedules/upcoming.json"
MY_UPCOMING_URL = f"https://3.basecampapi.com{MY_UPCOMING_PATH}"


class TestMyUpcomingSchedule:
    """The current user's own upcoming schedule: the same three arrays, in the
    same reduced calendar shapes, as ``upcoming``."""

    @respx.mock
    def test_sends_both_bounds_and_returns_the_reduced_projection(self):
        route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=FIXTURE))

        c = Client(access_token="test-token")
        result = c.for_account("12345").reports.get_my_upcoming_schedule(
            window_starts_on="2026-06-01", window_ends_on="2026-06-30"
        )
        c.close()

        request = route.calls.last.request
        assert request.url.path == MY_UPCOMING_PATH
        assert dict(request.url.params) == {"window_starts_on": "2026-06-01", "window_ends_on": "2026-06-30"}
        _assert_reduced_projection(result)

    @respx.mock
    def test_sends_time_zone_alongside_the_window(self):
        my_route = respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=FIXTURE))
        route = respx.get("https://3.basecampapi.com/12345/reports/schedules/upcoming.json").mock(
            return_value=httpx.Response(200, json=FIXTURE)
        )

        c = Client(access_token="test-token")
        reports = c.for_account("12345").reports
        reports.get_my_upcoming_schedule(
            window_starts_on="2026-06-01", window_ends_on="2026-06-30", time_zone="America/Los_Angeles"
        )
        reports.upcoming(window_starts_on="2026-06-01", window_ends_on="2026-06-30", time_zone="Europe/Berlin")
        c.close()

        window = {"window_starts_on": "2026-06-01", "window_ends_on": "2026-06-30"}
        assert dict(my_route.calls.last.request.url.params) == {**window, "time_zone": "America/Los_Angeles"}
        assert dict(route.calls.last.request.url.params) == {**window, "time_zone": "Europe/Berlin"}

    @respx.mock
    def test_a_malformed_window_is_a_validation_error(self):
        respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(400))

        c = Client(access_token="test-token")
        with pytest.raises(ValidationError):
            c.for_account("12345").reports.get_my_upcoming_schedule(
                window_starts_on="nope", window_ends_on="2026-06-30"
            )
        c.close()

    def test_both_window_bounds_are_required(self):
        c = Client(access_token="test-token")
        with pytest.raises(TypeError):
            c.for_account("12345").reports.get_my_upcoming_schedule(window_starts_on="2026-01-01")
        c.close()

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_returns_the_reduced_projection(self):
        respx.get(MY_UPCOMING_URL).mock(return_value=httpx.Response(200, json=FIXTURE))

        c = AsyncClient(access_token="test-token")
        result = await c.for_account("12345").reports.get_my_upcoming_schedule(
            window_starts_on="2026-06-01", window_ends_on="2026-06-30"
        )
        await c.close()

        _assert_reduced_projection(result)


PROGRESS_URL = "https://3.basecampapi.com/12345/reports/progress.json"
PROGRESS_FILTERS = {
    "date": "2026-08-30",
    "project_ids": [27, 45144734],
    "people_ids": [49285301],
    "filter": "everything",
    "page": 2,
}
PROGRESS_RANGE = {"since": "2026-08-01", "until": "2026-08-30"}


def _assert_progress_filters_on_the_wire(request: httpx.Request) -> None:
    params = request.url.params
    assert params.get("date") == "2026-08-30"
    assert params.get_list("project_ids[]") == ["27", "45144734"]
    assert params.get_list("people_ids[]") == ["49285301"]
    assert params.get("filter") == "everything"
    assert params.get("page") == "2"
    assert "project_ids" not in params
    assert "people_ids" not in params


class TestSyncProgress:
    @respx.mock
    def test_sends_date_and_filters_as_bc3_reads_them(self):
        route = respx.get(PROGRESS_URL).mock(return_value=httpx.Response(200, json=[]))

        c = Client(access_token="test-token")
        list(c.for_account("12345").reports.progress(**PROGRESS_FILTERS))
        c.close()

        _assert_progress_filters_on_the_wire(route.calls[0].request)

    @respx.mock
    def test_sends_a_range_of_days(self):
        route = respx.get(PROGRESS_URL).mock(return_value=httpx.Response(200, json=[]))

        c = Client(access_token="test-token")
        reports = c.for_account("12345").reports
        list(reports.progress(**PROGRESS_RANGE))
        reports.progress_page(**PROGRESS_RANGE)
        list(reports.progress(since="2026-08-01"))
        c.close()

        assert [call.request.url.query for call in route.calls] == [
            b"since=2026-08-01&until=2026-08-30",
            b"since=2026-08-01&until=2026-08-30",
            b"since=2026-08-01",
        ]

    @respx.mock
    def test_sends_no_query_when_unfiltered(self):
        route = respx.get(PROGRESS_URL).mock(return_value=httpx.Response(200, json=[]))

        c = Client(access_token="test-token")
        list(c.for_account("12345").reports.progress())
        c.close()

        assert route.calls[0].request.url.query == b""


class TestAsyncProgress:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sends_date_and_filters_as_bc3_reads_them(self):
        route = respx.get(PROGRESS_URL).mock(return_value=httpx.Response(200, json=[]))

        c = AsyncClient(access_token="test-token")
        await c.for_account("12345").reports.progress(**PROGRESS_FILTERS)
        await c.close()

        _assert_progress_filters_on_the_wire(route.calls[0].request)

    @respx.mock
    @pytest.mark.asyncio
    async def test_sends_a_range_of_days(self):
        route = respx.get(PROGRESS_URL).mock(return_value=httpx.Response(200, json=[]))

        c = AsyncClient(access_token="test-token")
        reports = c.for_account("12345").reports
        await reports.progress(**PROGRESS_RANGE)
        await reports.progress_page(**PROGRESS_RANGE)
        await c.close()

        assert [call.request.url.query for call in route.calls] == [b"since=2026-08-01&until=2026-08-30"] * 2
