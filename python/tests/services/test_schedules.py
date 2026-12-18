"""Tests for the schedule-entry update / edit / replace surface (sync + async).

Basecamp keeps every field an entry update leaves out (bc3#15113), so
``update_entry`` is one PUT of the fields its caller set and ``edit_entry``
PUTs the fields its block assigned, keyed on the assignment, not on a
comparison with the read. ``replace_entry`` still writes the whole writable
state, sending ``""`` for an unset summary or description and ``False`` for an
unset ``all_day``.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ApiError, UsageError
from basecamp.hooks import BasecampHooks, OperationInfo

BASE = "https://3.basecampapi.com/12345"
ENTRY_URL = f"{BASE}/schedule_entries/5001.json"

_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures"


def load_fixture(rel: str) -> dict:
    return json.loads((_FIXTURES / rel).read_text(encoding="utf-8"))


def _entry(entry_id: int = 5001, **overrides) -> dict:
    # Source the full validated fixture for shape (every required ScheduleEntry
    # field is present), then pin the test-critical values the assertions trace
    # through to the PUT body. `url` is deliberately the entry's own Basecamp
    # API URL and `join_url` the meeting link: the composite must never confuse
    # them.
    return {
        **load_fixture("schedules/entry_get.json"),
        "id": entry_id,
        "summary": "Team Meeting",
        "starts_at": "2026-06-05T06:00:00Z",
        "ends_at": "2026-06-05T08:30:00Z",
        "description": "<div>Agenda in the doc.</div>",
        "all_day": False,
        "url": f"https://3.basecampapi.com/12345/buckets/1/schedule_entries/{entry_id}.json",
        "join_url": "https://meet.example.com/team",
        "highlighted": True,
        **overrides,
    }


def _put_body(route) -> dict:
    return json.loads(route.calls[-1].request.content)


class _RecordingHooks(BasecampHooks):
    def __init__(self) -> None:
        self.operations: list[str] = []

    def on_operation_start(self, info: OperationInfo) -> None:
        self.operations.append(f"{info.service}.{info.operation}")


def _sync_schedules(hooks: BasecampHooks | None = None):
    return Client(access_token="test-token", hooks=hooks).for_account("12345").schedules


def _async_schedules(hooks: BasecampHooks | None = None):
    return AsyncClient(access_token="test-token", hooks=hooks).for_account("12345").schedules


def _routes(entry: dict | None = None):
    body = _entry() if entry is None else entry
    get_route = respx.get(ENTRY_URL).mock(return_value=httpx.Response(200, json=body))
    put_route = respx.put(ENTRY_URL).mock(return_value=httpx.Response(200, json=_entry(summary="written")))
    return get_route, put_route


_ALL_ENTRY_FIELDS = {
    "summary",
    "starts_at",
    "ends_at",
    "description",
    "participant_ids",
    "all_day",
    "notify",
    "url",
    "highlighted",
}


class TestSyncUpdate:
    """update_entry is one PUT of exactly the fields the caller set."""

    @respx.mock
    def test_summary_only_update_reads_then_puts_only_the_summary(self):
        get_route, put_route = _routes()

        result = _sync_schedules().update_entry(entry_id=5001, summary="Team Sync")

        assert get_route.call_count == 1
        assert put_route.call_count == 1
        assert [c.request.method for c in respx.calls] == ["GET", "PUT"]
        assert get_route.calls[0].request.headers["Cache-Control"] == "no-cache"
        # Nothing from the read is written.
        assert _put_body(put_route) == {"summary": "Team Sync"}
        assert result["summary"] == "written"

    @respx.mock
    def test_explicit_empties_are_sent_and_clear(self):
        _, put_route = _routes()

        _sync_schedules().update_entry(entry_id=5001, description="", participant_ids=[], url="", highlighted=False)

        assert _put_body(put_route) == {"description": "", "participant_ids": [], "url": "", "highlighted": False}

    @respx.mock
    def test_notify_is_sent_only_when_true(self):
        # Basecamp acts on the key's presence: a sent False would recompute a
        # drafted entry's subscribers just as True does.
        _, put_route = _routes()

        _sync_schedules().update_entry(entry_id=5001, summary="x")
        assert "notify" not in _put_body(put_route)

        _sync_schedules().update_entry(entry_id=5001, summary="x", notify=False)
        assert _put_body(put_route) == {"summary": "x"}

        _sync_schedules().update_entry(entry_id=5001, summary="x", notify=True)
        assert _put_body(put_route) == {"summary": "x", "notify": True}

    @respx.mock
    def test_every_field_at_once(self):
        _, put_route = _routes()

        _sync_schedules().update_entry(
            entry_id=5001,
            summary="s",
            starts_at="2026-06-05",
            ends_at="2026-06-05",
            description="d",
            all_day=True,
            participant_ids=[1],
            url="https://meet.example.com/x",
            highlighted=True,
            notify=True,
        )

        assert set(_put_body(put_route)) == _ALL_ENTRY_FIELDS

    @respx.mock
    def test_hooks_observe_get_entry_then_replace_entry(self):
        _routes()

        hooks = _RecordingHooks()
        _sync_schedules(hooks).update_entry(entry_id=5001, summary="observed")

        assert hooks.operations == ["schedules.get_entry", "schedules.replace_entry"]


class TestSyncEdit:
    """edit_entry GETs, then PUTs only the fields its block assigned."""

    @respx.mock
    def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            assert e.summary == "Team Meeting"
            assert e.starts_at == "2026-06-05T06:00:00Z"
            assert e.ends_at == "2026-06-05T08:30:00Z"
            assert e.description == "<div>Agenda in the doc.</div>"
            assert e.all_day is False
            assert e.url == "https://meet.example.com/team"
            assert e.highlighted is True
            assert e.notify is False
            e.description = ""

        assert _put_body(put_route) == {"description": ""}
        assert e.result["summary"] == "written"

    @respx.mock
    def test_assigning_the_read_backs_own_value_still_sends_it(self):
        _, put_route = _routes()

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            e.url = e.url
            e.highlighted = e.highlighted
            e.all_day = e.all_day

        assert _put_body(put_route) == {"url": "https://meet.example.com/team", "highlighted": True, "all_day": False}

    @respx.mock
    def test_participants_are_seeded_from_the_read_and_string_ids_are_read(self):
        _, put_route = _routes(_entry(participants=[{"id": "1049715915", "name": "Ann"}, {"id": "+007", "name": "Bo"}]))

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            e.participant_ids = [*e.participant_ids, 1049715914]

        assert _put_body(put_route) == {"participant_ids": [1049715915, 7, 1049715914]}

    @respx.mock
    def test_a_block_that_assigns_nothing_sends_no_put_and_returns_the_read(self):
        _, put_route = _routes()

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            _ = e.url

        assert not put_route.called
        assert e.result["summary"] == "Team Meeting"

    @respx.mock
    def test_assigning_none_sends_nothing_for_that_field(self):
        _, put_route = _routes()

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            e.url = None  # type: ignore[assignment]
            e.summary = "kept"

        assert _put_body(put_route) == {"summary": "kept"}

    @respx.mock
    def test_notify_rides_along_but_alone_sends_no_put(self):
        _, put_route = _routes()

        for notify in (True, False):
            with _sync_schedules().edit_entry(entry_id=5001) as e:
                e.notify = notify
            assert not put_route.called
            assert e.result["summary"] == "Team Meeting"

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            e.summary = "x"
            e.notify = False
        assert _put_body(put_route) == {"summary": "x"}

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            e.summary = "x"
            e.notify = True
        assert _put_body(put_route) == {"summary": "x", "notify": True}

    @respx.mock
    def test_changing_participants_in_place_counts_as_assigning_them(self):
        _, put_route = _routes(_entry(participants=[{"id": 1, "name": "Ann"}]))

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            e.participant_ids.append(2)

        assert _put_body(put_route) == {"participant_ids": [1, 2]}

    @respx.mock
    def test_absent_join_url_and_highlight_seed_empty(self):
        _, put_route = _routes(_entry(join_url=None, highlighted=None))

        with _sync_schedules().edit_entry(entry_id=5001) as e:
            assert e.url == ""
            assert e.highlighted is False

        assert not put_route.called

    @respx.mock
    def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"), _sync_schedules().edit_entry(entry_id=5001) as e:
            e.summary = "never written"
            raise RuntimeError("abort")

        assert not put_route.called

    @respx.mock
    def test_result_raises_before_completion(self):
        _routes()

        edit = _sync_schedules().edit_entry(entry_id=5001)
        with pytest.raises(RuntimeError, match="edit has not completed"):
            _ = edit.result

    @respx.mock
    def test_hooks_observe_get_entry_then_replace_entry(self):
        _routes()

        hooks = _RecordingHooks()
        with _sync_schedules(hooks).edit_entry(entry_id=5001) as e:
            e.summary = "observed"

        assert hooks.operations == ["schedules.get_entry", "schedules.replace_entry"]


# --- a read that is not this entry's own state --------------------------------

_RECURRENCE = {"frequency": "every_week", "days": [5], "hour": 6, "minute": 0, "start_date": "2026-06-05"}


class TestRefusesAnotherEntrysRead:
    """A recurring entry's GET, followed to one of its occurrences, reads that
    occurrence; a read answering for another id was not addressed by the call.
    update_entry and edit_entry, sync and async, stop before any PUT (and
    edit_entry before its block runs)."""

    @respx.mock
    def test_update_refuses_a_recurring_entry_after_the_read(self):
        get_route, put_route = _routes(_entry(recurrence_schedule=_RECURRENCE))

        with pytest.raises(UsageError) as info:
            _sync_schedules().update_entry(entry_id=5001, summary="never written")

        assert info.value.code == "usage"
        assert "recurs;" in str(info.value)
        assert "update_entry" in str(info.value)
        assert "get_entry_occurrence" in (info.value.hint or "")
        assert get_route.call_count == 1
        assert not put_route.called

    @respx.mock
    def test_update_refuses_a_read_for_another_entry(self):
        _, put_route = _routes(_entry(entry_id=5002))

        with pytest.raises(UsageError) as info:
            _sync_schedules().update_entry(entry_id=5001, summary="never written")

        assert "entry 5002" in str(info.value)
        assert "replace_entry" in (info.value.hint or "")
        assert not put_route.called

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_update_refuses_a_recurring_entry_and_another_entrys_read(self):
        _, put_route = _routes(_entry(recurrence_schedule=_RECURRENCE))
        with pytest.raises(UsageError):
            await _async_schedules().update_entry(entry_id=5001, summary="never written")

        respx.get(ENTRY_URL).mock(return_value=httpx.Response(200, json=_entry(entry_id=5002)))
        with pytest.raises(UsageError):
            await _async_schedules().update_entry(entry_id=5001, summary="never written")

        assert not put_route.called

    @respx.mock
    def test_refuses_a_recurring_entry_before_the_block_runs(self):
        _, put_route = _routes(_entry(recurrence_schedule=_RECURRENCE))
        ran = False

        with pytest.raises(UsageError) as info, _sync_schedules().edit_entry(entry_id=5001) as e:
            ran = True
            e.summary = "never written"

        assert not ran
        assert "recurs;" in str(info.value)
        assert "get_entry_occurrence" in (info.value.hint or "")
        assert not put_route.called

    @respx.mock
    def test_refuses_a_read_for_another_entry(self):
        _, put_route = _routes(_entry(entry_id=5002))

        with pytest.raises(UsageError) as info, _sync_schedules().edit_entry(entry_id=5001) as e:
            e.summary = "never written"

        assert "entry 5002" in str(info.value)
        assert not put_route.called

    @respx.mock
    def test_refuses_a_read_that_is_not_an_object(self):
        respx.get(ENTRY_URL).mock(return_value=httpx.Response(200, json=[]))
        put_route = respx.put(ENTRY_URL).mock(return_value=httpx.Response(200, json=_entry()))

        with pytest.raises(UsageError), _sync_schedules().edit_entry(entry_id=5001) as e:
            e.summary = "never written"

        assert not put_route.called

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_refuses_a_recurring_entry(self):
        _, put_route = _routes(_entry(recurrence_schedule=_RECURRENCE))

        with pytest.raises(UsageError):
            async with _async_schedules().edit_entry(entry_id=5001) as e:
                e.summary = "never written"

        assert not put_route.called


class TestSyncReplace:
    @respx.mock
    def test_a_recurring_entrys_redirect_is_raised_not_followed(self):
        get_route = respx.get(ENTRY_URL).mock(return_value=httpx.Response(200, json=_entry()))
        put_route = respx.put(ENTRY_URL).mock(
            return_value=httpx.Response(302, headers={"Location": f"{BASE}/schedule_entries/5001/occurrences/20260605"})
        )

        with pytest.raises(ApiError) as info:
            _sync_schedules().replace_entry(entry_id=5001, summary="x", starts_at="a", ends_at="b")

        assert info.value.http_status == 302
        assert not get_route.called
        assert put_route.call_count == 1

    @respx.mock
    def test_sparse_replace_issues_no_get_and_sends_unset_clearables_cleared(self):
        get_route, put_route = _routes()

        result = _sync_schedules().replace_entry(
            entry_id=5001,
            summary="Team Meeting",
            starts_at="2026-06-05T06:00:00Z",
            ends_at="2026-06-05T08:30:00Z",
        )

        assert result["id"] == 5001
        assert not get_route.called, "replace_entry is the deliberate overwrite — it reads nothing first"
        assert respx.calls.call_count == 1
        # description and all_day go out as their clears; participant_ids, url,
        # highlighted and notify are not cleared by replace, so unset they stay
        # off the wire.
        assert _put_body(put_route) == {
            "summary": "Team Meeting",
            "starts_at": "2026-06-05T06:00:00Z",
            "ends_at": "2026-06-05T08:30:00Z",
            "description": "",
            "all_day": False,
        }

    @respx.mock
    def test_replace_unset_summary_is_sent_empty(self):
        _, put_route = _routes()

        _sync_schedules().replace_entry(entry_id=5001, starts_at="2026-06-05T06:00:00Z", ends_at="2026-06-05T08:30:00Z")

        assert _put_body(put_route) == {
            "summary": "",
            "starts_at": "2026-06-05T06:00:00Z",
            "ends_at": "2026-06-05T08:30:00Z",
            "description": "",
            "all_day": False,
        }

    @respx.mock
    def test_replace_caller_values_win_over_the_fill(self):
        _, put_route = _routes()

        _sync_schedules().replace_entry(
            entry_id=5001,
            summary="Offsite",
            starts_at="2026-06-05",
            ends_at="2026-06-06",
            description="<p>agenda</p>",
            all_day=True,
            notify=True,
        )

        assert _put_body(put_route) == {
            "summary": "Offsite",
            "starts_at": "2026-06-05",
            "ends_at": "2026-06-06",
            "description": "<p>agenda</p>",
            "all_day": True,
            "notify": True,
        }

    @respx.mock
    def test_replace_sends_explicit_empties(self):
        _, put_route = _routes()

        _sync_schedules().replace_entry(
            entry_id=5001,
            summary="Team Meeting",
            starts_at="2026-06-05T06:00:00Z",
            ends_at="2026-06-05T08:30:00Z",
            participant_ids=[],
            url="",
            highlighted=False,
        )

        body = _put_body(put_route)
        assert body["participant_ids"] == []
        assert body["url"] == ""
        assert body["highlighted"] is False


class TestAsyncUpdate:
    @respx.mock
    @pytest.mark.asyncio
    async def test_summary_only_update_reads_then_puts_only_the_summary(self):
        get_route, put_route = _routes()

        result = await _async_schedules().update_entry(entry_id=5001, summary="Team Sync")

        assert get_route.call_count == 1
        assert _put_body(put_route) == {"summary": "Team Sync"}
        assert result["summary"] == "written"

    @respx.mock
    @pytest.mark.asyncio
    async def test_notify_false_is_not_sent(self):
        _, put_route = _routes()

        await _async_schedules().update_entry(entry_id=5001, summary="x", notify=False)

        assert _put_body(put_route) == {"summary": "x"}


class TestAsyncEdit:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        async with _async_schedules().edit_entry(entry_id=5001) as e:
            e.url = e.url

        assert _put_body(put_route) == {"url": "https://meet.example.com/team"}

    @respx.mock
    @pytest.mark.asyncio
    async def test_a_block_that_assigns_nothing_sends_no_put(self):
        _, put_route = _routes()

        async with _async_schedules().edit_entry(entry_id=5001) as e:
            pass

        assert not put_route.called
        assert e.result["summary"] == "Team Meeting"

    @respx.mock
    @pytest.mark.asyncio
    async def test_notify_false_is_not_sent(self):
        _, put_route = _routes()

        async with _async_schedules().edit_entry(entry_id=5001) as e:
            e.summary = "x"
            e.notify = False

        assert _put_body(put_route) == {"summary": "x"}

    @respx.mock
    @pytest.mark.asyncio
    async def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"):
            async with _async_schedules().edit_entry(entry_id=5001) as e:
                e.summary = "never written"
                raise RuntimeError("abort")

        assert not put_route.called


class TestAsyncReplace:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sparse_replace_issues_no_get(self):
        get_route, put_route = _routes()

        await _async_schedules().replace_entry(
            entry_id=5001,
            summary="verbatim",
            starts_at="2026-06-05T06:00:00Z",
            ends_at="2026-06-05T08:30:00Z",
        )

        assert not get_route.called
        assert respx.calls.call_count == 1
        assert _put_body(put_route) == {
            "summary": "verbatim",
            "starts_at": "2026-06-05T06:00:00Z",
            "ends_at": "2026-06-05T08:30:00Z",
            "description": "",
            "all_day": False,
        }
