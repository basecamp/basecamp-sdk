"""Tests for the BubbleUpsService (per-recording bubble-up create/delete)."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ForbiddenError, NotFoundError

BASE = "https://3.basecampapi.com/12345"


def _bubble_ups():
    return Client(access_token="test-token").for_account("12345").bubble_ups


class TestCreateBubbleUp:
    @respx.mock
    def test_schedules_with_at_on_the_wire(self):
        route = respx.post(f"{BASE}/recordings/900/bubble_up.json").mock(return_value=httpx.Response(204))

        _bubble_ups().create_bubble_up(recording_id=900, at="2026-09-10T09:00:00Z")

        assert json.loads(route.calls.last.request.content) == {"at": "2026-09-10T09:00:00Z"}

    @respx.mock
    def test_omits_at_when_absent(self):
        route = respx.post(f"{BASE}/recordings/900/bubble_up.json").mock(return_value=httpx.Response(204))

        _bubble_ups().create_bubble_up(recording_id=900)

        assert "at" not in json.loads(route.calls.last.request.content)

    @respx.mock
    def test_404_surfaces_as_not_found(self):
        respx.post(f"{BASE}/recordings/999/bubble_up.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            _bubble_ups().create_bubble_up(recording_id=999)


class TestDeleteBubbleUp:
    @respx.mock
    def test_pops_the_bubble_up(self):
        route = respx.delete(f"{BASE}/recordings/900/bubble_up.json").mock(return_value=httpx.Response(204))

        _bubble_ups().delete_bubble_up(recording_id=900)

        assert route.called

    @respx.mock
    def test_403_surfaces_as_forbidden(self):
        respx.delete(f"{BASE}/recordings/900/bubble_up.json").mock(
            return_value=httpx.Response(403, json={"error": "Forbidden"})
        )

        with pytest.raises(ForbiddenError):
            _bubble_ups().delete_bubble_up(recording_id=900)


class TestAsyncCreateBubbleUp:
    @respx.mock
    @pytest.mark.asyncio
    async def test_schedules_with_at_on_the_wire(self):
        route = respx.post(f"{BASE}/recordings/900/bubble_up.json").mock(return_value=httpx.Response(204))

        client = AsyncClient(access_token="test-token")
        await client.for_account("12345").bubble_ups.create_bubble_up(recording_id=900, at="2026-09-10T09:00:00Z")
        await client.close()

        assert json.loads(route.calls.last.request.content) == {"at": "2026-09-10T09:00:00Z"}

    @respx.mock
    @pytest.mark.asyncio
    async def test_omits_at_when_absent(self):
        route = respx.post(f"{BASE}/recordings/900/bubble_up.json").mock(return_value=httpx.Response(204))

        client = AsyncClient(access_token="test-token")
        await client.for_account("12345").bubble_ups.create_bubble_up(recording_id=900)
        await client.close()

        assert "at" not in json.loads(route.calls.last.request.content)

    @respx.mock
    @pytest.mark.asyncio
    async def test_404_surfaces_as_not_found(self):
        respx.post(f"{BASE}/recordings/999/bubble_up.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        client = AsyncClient(access_token="test-token")
        with pytest.raises(NotFoundError):
            await client.for_account("12345").bubble_ups.create_bubble_up(recording_id=999)
        await client.close()


class TestAsyncDeleteBubbleUp:
    @respx.mock
    @pytest.mark.asyncio
    async def test_pops_the_bubble_up(self):
        route = respx.delete(f"{BASE}/recordings/900/bubble_up.json").mock(return_value=httpx.Response(204))

        client = AsyncClient(access_token="test-token")
        await client.for_account("12345").bubble_ups.delete_bubble_up(recording_id=900)
        await client.close()

        assert route.called

    @respx.mock
    @pytest.mark.asyncio
    async def test_403_surfaces_as_forbidden(self):
        respx.delete(f"{BASE}/recordings/900/bubble_up.json").mock(
            return_value=httpx.Response(403, json={"error": "Forbidden"})
        )

        client = AsyncClient(access_token="test-token")
        with pytest.raises(ForbiddenError):
            await client.for_account("12345").bubble_ups.delete_bubble_up(recording_id=900)
        await client.close()


_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "bubble_ups"


def _fixture(name: str) -> dict:
    return json.loads((_FIXTURES / name).read_text())


class TestGetBubbleUp:
    @respx.mock
    def test_reads_a_null_bubble_up_at(self):
        respx.get(f"{BASE}/recordings/900/bubble_up.json").mock(
            return_value=httpx.Response(200, json=_fixture("get.json"))
        )

        assert _bubble_ups().get_bubble_up(recording_id=900) == {"bubbled": False, "bubble_up_at": None}

    @respx.mock
    def test_reads_a_scheduled_time(self):
        respx.get(f"{BASE}/recordings/900/bubble_up.json").mock(
            return_value=httpx.Response(200, json=_fixture("get-scheduled.json"))
        )

        status = _bubble_ups().get_bubble_up(recording_id=900)

        assert status["bubbled"] is False
        assert status["bubble_up_at"] == "2026-12-16T08:00:00Z"

    @respx.mock
    def test_404_surfaces_as_not_found(self):
        respx.get(f"{BASE}/recordings/999/bubble_up.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            _bubble_ups().get_bubble_up(recording_id=999)

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_reads_the_status(self):
        respx.get(f"{BASE}/recordings/900/bubble_up.json").mock(
            return_value=httpx.Response(200, json={"bubbled": True, "bubble_up_at": None})
        )

        client = AsyncClient(access_token="test-token")
        status = await client.for_account("12345").bubble_ups.get_bubble_up(recording_id=900)
        await client.close()

        assert status == {"bubbled": True, "bubble_up_at": None}
