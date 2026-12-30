"""Tests for schedule entry occurrence operation metadata (sync + async).

The occurrence path ends in ``{date}`` (a string), not an ``Id``-suffixed
param. ``resource_id`` must fall back to the entry id, never the date string.
"""

from __future__ import annotations

import json

import httpx
import pytest
import respx

from basecamp import AsyncClient, BasecampError, Client
from basecamp.hooks import BasecampHooks, OperationInfo

ENTRIES_URL = "https://3.basecampapi.com/12345/schedules/456/entries.json"
OCCURRENCE_URL = "https://3.basecampapi.com/12345/schedule_entries/789/occurrences/2024-12-22.json"


class _RecordingHooks(BasecampHooks):
    def __init__(self) -> None:
        self.operations: list[OperationInfo] = []

    def on_operation_start(self, info: OperationInfo) -> None:
        self.operations.append(info)


def _occurrence() -> dict:
    return {"id": 789, "summary": "Team Meeting", "occurrence_date": "2024-12-22"}


class TestSyncScheduleOccurrence:
    @respx.mock
    def test_get_entry_occurrence_scopes_resource_to_entry_id(self):
        respx.get(OCCURRENCE_URL).mock(return_value=httpx.Response(200, json=_occurrence()))

        hooks = _RecordingHooks()
        c = Client(access_token="test-token", hooks=hooks)
        c.for_account("12345").schedules.get_entry_occurrence(entry_id=789, date="2024-12-22")
        c.close()

        assert len(hooks.operations) == 1
        info = hooks.operations[0]
        assert info.service == "schedules"
        assert info.operation == "get_entry_occurrence"
        assert info.resource_id == 789


class TestAsyncScheduleOccurrence:
    @pytest.mark.asyncio
    @respx.mock
    async def test_get_entry_occurrence_scopes_resource_to_entry_id(self):
        respx.get(OCCURRENCE_URL).mock(return_value=httpx.Response(200, json=_occurrence()))

        hooks = _RecordingHooks()
        c = AsyncClient(access_token="test-token", hooks=hooks)
        await c.for_account("12345").schedules.get_entry_occurrence(entry_id=789, date="2024-12-22")
        await c.close()

        assert len(hooks.operations) == 1
        info = hooks.operations[0]
        assert info.service == "schedules"
        assert info.operation == "get_entry_occurrence"
        assert info.resource_id == 789


class TestScheduleEntryRecurrence:
    @respx.mock
    def test_create_entry_sends_time_zone_name_only_when_set(self):
        route = respx.post(ENTRIES_URL).mock(return_value=httpx.Response(201, json={"id": 790, "summary": "Standup"}))

        c = Client(access_token="test-token")
        schedules = c.for_account("12345").schedules
        schedules.create_entry(
            schedule_id=456,
            summary="Standup",
            starts_at="2026-03-02T15:00:00Z",
            ends_at="2026-03-02T15:15:00Z",
            recurrence_schedule={"frequency": "every_week"},
            time_zone_name="America/Chicago",
        )
        with_zone = json.loads(route.calls.last.request.content)
        schedules.create_entry(
            schedule_id=456, summary="Standup", starts_at="2026-03-02T15:00:00Z", ends_at="2026-03-02T15:15:00Z"
        )
        without_zone = json.loads(route.calls.last.request.content)
        c.close()

        assert with_zone["time_zone_name"] == "America/Chicago"
        assert "time_zone_name" not in without_zone

    @respx.mock
    def test_create_entry_sends_recurrence_and_decodes_it(self):
        recurrence = {
            "frequency": "every_month",
            "days": None,
            "hour": 15,
            "minute": 0,
            "week_instance": -1,
            "week_interval": None,
            "month_interval": None,
            "start_date": "2026-01-27",
            "end_date": "2026-12-31",
            "duration": 3600,
        }
        route = respx.post(ENTRIES_URL).mock(
            return_value=httpx.Response(
                201, json={"id": 789, "summary": "Monthly review", "recurrence_schedule": recurrence}
            )
        )

        c = Client(access_token="test-token")
        entry = c.for_account("12345").schedules.create_entry(
            schedule_id=456,
            summary="Monthly review",
            starts_at="2026-01-27T15:00:00Z",
            ends_at="2026-01-27T16:00:00Z",
            recurrence_schedule={"frequency": "every_month", "week_instance": -1},
            recurs_until="2026-12-31",
        )
        c.close()

        body = json.loads(route.calls.last.request.content)
        assert body["recurrence_schedule"] == {"frequency": "every_month", "week_instance": -1}
        assert body["recurs_until"] == "2026-12-31"
        assert entry["recurrence_schedule"] == recurrence

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_create_entry_sends_recurrence_and_decodes_it(self):
        recurrence = {
            "frequency": "custom_week",
            "days": [1],
            "hour": 9,
            "minute": 30,
            "week_instance": None,
            "week_interval": 3,
            "month_interval": None,
            "start_date": "2026-01-05",
            "end_date": None,
            "duration": 1800,
        }
        route = respx.post(ENTRIES_URL).mock(
            return_value=httpx.Response(201, json={"id": 790, "summary": "Planning", "recurrence_schedule": recurrence})
        )

        c = AsyncClient(access_token="test-token")
        entry = await c.for_account("12345").schedules.create_entry(
            schedule_id=456,
            summary="Planning",
            starts_at="2026-01-05T09:30:00Z",
            ends_at="2026-01-05T10:00:00Z",
            recurrence_schedule={"frequency": "custom_week", "week_interval": 3},
            recurs_until="2026-06-30",
        )
        await c.close()

        body = json.loads(route.calls.last.request.content)
        assert body["recurrence_schedule"] == {"frequency": "custom_week", "week_interval": 3}
        assert body["recurs_until"] == "2026-06-30"
        assert entry["recurrence_schedule"] == recurrence


CHANGE = {"starts_at": "2024-12-23T09:00:00Z", "ends_at": "2024-12-23T10:00:00Z"}


class TestReplaceEntryOccurrence:
    @respx.mock
    def test_sends_the_members_given(self):
        put = respx.put(OCCURRENCE_URL).mock(return_value=httpx.Response(200, json={**_occurrence(), "id": 790}))
        change = {
            **CHANGE,
            "apply_edits_to_future": True,
            "recurrence_schedule": {"frequency": "every_other_week"},
        }

        entry = (
            Client(access_token="test-token")
            .for_account("12345")
            .schedules.replace_entry_occurrence(entry_id=789, date="2024-12-22", **change)
        )

        assert entry["id"] == 790
        assert json.loads(put.calls[0].request.content) == change

    # A saved change has already split the series, so it is never sent again.
    @respx.mock
    @pytest.mark.parametrize("status", [404, 429, 503])
    def test_is_sent_once(self, status):
        put = respx.put(OCCURRENCE_URL).mock(return_value=httpx.Response(status))

        with pytest.raises(BasecampError):
            Client(access_token="test-token").for_account("12345").schedules.replace_entry_occurrence(
                entry_id=789, date="2024-12-22", **CHANGE
            )

        assert put.call_count == 1

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_twin_is_sent_once(self):
        put = respx.put(OCCURRENCE_URL).mock(return_value=httpx.Response(503))

        with pytest.raises(BasecampError):
            await (
                AsyncClient(access_token="test-token")
                .for_account("12345")
                .schedules.replace_entry_occurrence(entry_id=789, date="2024-12-22", **CHANGE)
            )

        assert put.call_count == 1
