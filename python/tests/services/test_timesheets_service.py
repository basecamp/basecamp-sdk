"""Tests for timesheet entry operations (sync + async)."""

from __future__ import annotations

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import BasecampError, ForbiddenError

ENTRY_ID = 1069479555
# Flat and unscoped: entries hang off the account, not off a bucket.
ENTRY_PATH = f"/12345/timesheet_entries/{ENTRY_ID}.json"
ENTRY_URL = f"https://3.basecampapi.com{ENTRY_PATH}"

REPORT_URL = "https://3.basecampapi.com/12345/reports/timesheet.json"


def _query_pairs(request: httpx.Request) -> list[tuple[str, str]]:
    return list(request.url.params.multi_items())


class TestSyncTimesheetReport:
    # bc3's Reports::TimesheetsController reads start_date/end_date and
    # permit(bucket_ids: [], people_ids: []); it never read from, to or person_id.
    @respx.mock
    def test_sends_the_names_bc3_reads(self):
        route = respx.get(REPORT_URL).mock(return_value=httpx.Response(200, json=[]))

        c = Client(access_token="test-token")
        result = c.for_account("12345").timesheets.report(
            start_date="2024-01-01", end_date="2024-01-31", people_ids=[7, 8], bucket_ids=[100, 101]
        )
        c.close()

        assert list(result) == []
        pairs = _query_pairs(route.calls.last.request)
        assert sorted(pairs) == sorted(
            [
                ("start_date", "2024-01-01"),
                ("end_date", "2024-01-31"),
                ("people_ids[]", "7"),
                ("people_ids[]", "8"),
                ("bucket_ids[]", "100"),
                ("bucket_ids[]", "101"),
            ]
        )

    @respx.mock
    def test_start_date_without_end_date_is_a_400(self):
        route = respx.get(REPORT_URL).mock(return_value=httpx.Response(400))

        c = Client(access_token="test-token")
        with pytest.raises(BasecampError) as excinfo:
            c.for_account("12345").timesheets.report(start_date="2024-01-01")
        c.close()

        assert excinfo.value.http_status == 400
        assert _query_pairs(route.calls.last.request) == [("start_date", "2024-01-01")]


class TestAsyncTimesheetReport:
    @pytest.mark.asyncio
    @respx.mock
    async def test_sends_the_names_bc3_reads(self):
        route = respx.get(REPORT_URL).mock(return_value=httpx.Response(200, json=[]))

        c = AsyncClient(access_token="test-token")
        await c.for_account("12345").timesheets.report(start_date="2024-01-01", end_date="2024-01-31", people_ids=[7])
        await c.close()

        pairs = _query_pairs(route.calls.last.request)
        assert sorted(pairs) == sorted(
            [("start_date", "2024-01-01"), ("end_date", "2024-01-31"), ("people_ids[]", "7")]
        )


class TestSyncDestroyTimesheetEntry:
    @respx.mock
    def test_destroys_with_204(self):
        route = respx.delete(ENTRY_URL).mock(return_value=httpx.Response(204))

        c = Client(access_token="test-token")
        result = c.for_account("12345").timesheets.destroy(entry_id=ENTRY_ID)
        c.close()

        assert result is None
        assert route.called
        request = route.calls.last.request
        assert request.method == "DELETE"
        assert request.url.path == ENTRY_PATH

    @respx.mock
    def test_403_surfaces_as_forbidden(self):
        respx.delete(ENTRY_URL).mock(return_value=httpx.Response(403, json={"error": "Forbidden"}))

        c = Client(access_token="test-token")
        with pytest.raises(ForbiddenError) as excinfo:
            c.for_account("12345").timesheets.destroy(entry_id=ENTRY_ID)
        c.close()

        assert excinfo.value.http_status == 403
        assert excinfo.value.code == "forbidden"
        assert str(excinfo.value) == "Forbidden"


class TestAsyncDestroyTimesheetEntry:
    @pytest.mark.asyncio
    @respx.mock
    async def test_destroys_with_204(self):
        route = respx.delete(ENTRY_URL).mock(return_value=httpx.Response(204))

        c = AsyncClient(access_token="test-token")
        result = await c.for_account("12345").timesheets.destroy(entry_id=ENTRY_ID)
        await c.close()

        assert result is None
        assert route.called
        request = route.calls.last.request
        assert request.method == "DELETE"
        assert request.url.path == ENTRY_PATH

    @pytest.mark.asyncio
    @respx.mock
    async def test_403_surfaces_as_forbidden(self):
        respx.delete(ENTRY_URL).mock(return_value=httpx.Response(403, json={"error": "Forbidden"}))

        c = AsyncClient(access_token="test-token")
        with pytest.raises(ForbiddenError) as excinfo:
            await c.for_account("12345").timesheets.destroy(entry_id=ENTRY_ID)
        await c.close()

        assert excinfo.value.http_status == 403
        assert excinfo.value.code == "forbidden"
        assert str(excinfo.value) == "Forbidden"
