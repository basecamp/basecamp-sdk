"""Tests for the InternalService (sync + async).

Internal operations serve first-party clients (Basecamp's own apps and CLI):
BC3 answers a personal access token or third-party OAuth client with a 404
(401 for the device operations), so that is the error case each is tested against.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import AuthError, NotFoundError, ValidationError
from basecamp.generated.services.internal import AsyncInternalService, InternalService

BASE = "https://3.basecampapi.com/12345"
PING = json.loads(
    (Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "pings" / "get.json").read_text(encoding="utf-8")
)

AUTHOR = {
    "id": 1049715916,
    "name": "Cheryl Walters",
    "avatar_url": "https://3.basecamp-static.com/195539477/people/1049715916/avatar",
}

# A navigation entry is the GetPing projection plus reading state (unreads) or
# the latest line's excerpt (recents).
UNREAD = {
    **PING,
    "unread_count": 3,
    "unread_at": "2022-11-22T09:12:44.118Z",
    "read_at": "2022-11-22T08:00:00.000Z",
    "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
    "text_excerpt": "Shipping Friday?",
    "text_excerpt_author": AUTHOR,
}
RECENT = {
    **PING,
    "id": 2085958601,
    "title": "Annie Bryan",
    "named": False,
    "text_excerpt": "Thanks!",
    "text_excerpt_author": AUTHOR,
}


def _assignment(id: int, content: str) -> dict:
    return {
        "id": id,
        "app_url": f"https://3.basecamp.com/12345/buckets/2085958499/todos/{id}",
        "content": content,
        "due_on": "2026-12-04",
        "completed": False,
        "type": "todo",
        "bucket": {"id": 2085958499, "name": "The Leto Laptop"},
        "assignees": [{"id": 1049715914, "name": "Victor Cooper", "avatar_url": "https://example.com/avatar"}],
    }


ASSIGNMENTS = {
    "priorities": [_assignment(1069479801, "Ship the hardware")],
    "non_priorities": [_assignment(1069479802, "Write the launch post")],
}


def _internal():
    return Client(access_token="test-token").for_account("12345").internal


def _async_internal():
    return AsyncClient(access_token="test-token").for_account("12345").internal


def test_accessors():
    assert isinstance(_internal(), InternalService)
    assert isinstance(_async_internal(), AsyncInternalService)


class TestGetNavigationPings:
    @respx.mock
    def test_returns_unreads_and_recents_and_sends_limit(self):
        route = respx.get(f"{BASE}/my/navigation/pings.json").mock(
            return_value=httpx.Response(200, json={"unreads": [UNREAD], "recents": [RECENT]})
        )

        result = _internal().get_navigation_pings(limit=5)

        assert dict(route.calls.last.request.url.params) == {"limit": "5"}
        unread = result["unreads"][0]
        assert unread["id"] == 2085958600
        assert unread["unread_count"] == 3
        assert unread["text_excerpt_author"]["name"] == "Cheryl Walters"
        assert result["recents"][0]["named"] is False
        assert result["recents"][0]["text_excerpt"] == "Thanks!"

    @respx.mock
    def test_recents_is_absent_not_empty_when_omitted(self):
        route = respx.get(f"{BASE}/my/navigation/pings.json").mock(
            return_value=httpx.Response(200, json={"unreads": []})
        )

        result = _internal().get_navigation_pings()

        assert route.calls.last.request.url.query == b""
        assert result == {"unreads": []}

    @respx.mock
    def test_404_for_a_client_bc3_does_not_serve(self):
        respx.get(f"{BASE}/my/navigation/pings.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            _internal().get_navigation_pings()

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_returns_unreads(self):
        respx.get(f"{BASE}/my/navigation/pings.json").mock(
            return_value=httpx.Response(200, json={"unreads": [UNREAD], "recents": [RECENT]})
        )

        result = await _async_internal().get_navigation_pings(limit=5)

        assert result["unreads"][0]["unread_count"] == 3
        assert result["recents"][0]["id"] == 2085958601


class TestGetNavigationAssignments:
    @respx.mock
    def test_returns_priorities_and_non_priorities(self):
        respx.get(f"{BASE}/my/navigation/assignment.json").mock(return_value=httpx.Response(200, json=ASSIGNMENTS))

        result = _internal().get_navigation_assignments()

        assert result["priorities"][0]["content"] == "Ship the hardware"
        assert result["priorities"][0]["assignees"][0]["name"] == "Victor Cooper"
        assert result["non_priorities"][0]["id"] == 1069479802

    @respx.mock
    def test_404_for_a_client_bc3_does_not_serve(self):
        respx.get(f"{BASE}/my/navigation/assignment.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        with pytest.raises(NotFoundError):
            _internal().get_navigation_assignments()

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_returns_priorities(self):
        respx.get(f"{BASE}/my/navigation/assignment.json").mock(return_value=httpx.Response(200, json=ASSIGNMENTS))

        result = await _async_internal().get_navigation_assignments()

        assert result["non_priorities"][0]["content"] == "Write the launch post"


# Device registration (Internal::DevicesController). Unlike the navigation
# reads, bc3 refuses a client it does not trust with 401, not 404.
DEVICE = {
    "id": 1069479901,
    "user_id": 1049715920,
    "name": "Annie's iPhone",
    "platform": "ios",
    "token": "apns-device-token",
    "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
    "created_at": "2026-11-30T09:00:00.000Z",
    "updated_at": "2026-12-01T14:05:00.000Z",
}
DEVICE_URL = f"{BASE}/internal/devices/1069479901.json"


class TestDevices:
    @respx.mock
    def test_create_device_posts_a_flat_body(self):
        route = respx.post(f"{BASE}/internal/devices.json").mock(return_value=httpx.Response(200, json=DEVICE))

        result = _internal().create_device(
            name="Annie's iPhone", token=DEVICE["token"], platform="ios", uuid=DEVICE["uuid"]
        )

        assert json.loads(route.calls.last.request.content) == {
            "name": "Annie's iPhone",
            "token": DEVICE["token"],
            "platform": "ios",
            "uuid": DEVICE["uuid"],
        }
        assert result["id"] == 1069479901
        assert result["user_id"] == 1049715920

    @respx.mock
    def test_create_device_401_for_an_untrusted_client(self):
        respx.post(f"{BASE}/internal/devices.json").mock(return_value=httpx.Response(401))

        with pytest.raises(AuthError):
            _internal().create_device(name="Annie's iPhone", token=DEVICE["token"], platform="ios", uuid=DEVICE["uuid"])

    @respx.mock
    def test_get_device_reads_a_legacy_row(self):
        respx.get(DEVICE_URL).mock(return_value=httpx.Response(200, json={**DEVICE, "platform": None, "uuid": None}))

        result = _internal().get_device(device_id=1069479901)

        assert result["name"] == "Annie's iPhone"
        assert result["platform"] is None

    @respx.mock
    def test_get_device_404_for_another_users_device(self):
        respx.get(DEVICE_URL).mock(return_value=httpx.Response(404, json={"error": "Not found"}))

        with pytest.raises(NotFoundError):
            _internal().get_device(device_id=1069479901)

    @respx.mock
    def test_update_device_puts_only_the_members_given(self):
        route = respx.put(DEVICE_URL).mock(return_value=httpx.Response(204))

        assert _internal().update_device(device_id=1069479901, token="fresh-token") is None
        assert json.loads(route.calls.last.request.content) == {"token": "fresh-token"}

    @respx.mock
    def test_update_device_422(self):
        respx.put(DEVICE_URL).mock(return_value=httpx.Response(422, json={"platform": ["is not included in the list"]}))

        with pytest.raises(ValidationError):
            _internal().update_device(device_id=1069479901, platform="windows")

    @respx.mock
    def test_delete_device(self):
        route = respx.delete(DEVICE_URL).mock(return_value=httpx.Response(204))

        assert _internal().delete_device(device_id=1069479901) is None
        assert route.call_count == 1

    @respx.mock
    def test_delete_device_404(self):
        respx.delete(DEVICE_URL).mock(return_value=httpx.Response(404, json={"error": "Not found"}))

        with pytest.raises(NotFoundError):
            _internal().delete_device(device_id=1069479901)

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_create_device(self):
        respx.post(f"{BASE}/internal/devices.json").mock(return_value=httpx.Response(200, json=DEVICE))

        result = await _async_internal().create_device(
            name="Annie's iPhone", token=DEVICE["token"], platform="ios", uuid=DEVICE["uuid"]
        )

        assert result["uuid"] == DEVICE["uuid"]


REPLY_URL = f"{BASE}/internal/replies/1069479400.json"


@respx.mock
def test_create_reply_posts_the_content():
    route = respx.post(REPLY_URL).mock(return_value=httpx.Response(204))

    assert _internal().create_reply(recording_id=1069479400, content="On my way") is None
    assert json.loads(route.calls.last.request.content) == {"content": "On my way"}


@respx.mock
def test_create_reply_404():
    respx.post(REPLY_URL).mock(return_value=httpx.Response(404, json={"error": "Not found"}))

    with pytest.raises(NotFoundError):
        _internal().create_reply(recording_id=1069479400, content="On my way")


@respx.mock
@pytest.mark.asyncio
async def test_async_create_reply():
    route = respx.post(REPLY_URL).mock(return_value=httpx.Response(204))

    assert await _async_internal().create_reply(recording_id=1069479400, content="On my way") is None
    assert route.call_count == 1


class TestGetTimeZoneSuggestion:
    @respx.mock
    def test_returns_the_zone_to_offer_or_none(self):
        url = f"{BASE}/my/time_zone_suggestion.json"
        suggestion = {
            "time_zone_name": "London",
            "time_zone_label": "London",
            "current_time_zone_label": "UTC",
            "parts_on": "2027-03-28",
            "difference": 3600,
        }
        respx.get(url, params={"device_time_zone_name": "Europe/London"}).mock(
            return_value=httpx.Response(200, json=suggestion)
        )
        respx.get(url, params={"device_time_zone_name": "Etc/UTC"}).mock(return_value=httpx.Response(204))

        assert _internal().get_time_zone_suggestion(device_time_zone_name="Europe/London") == suggestion
        assert _internal().get_time_zone_suggestion(device_time_zone_name="Etc/UTC") is None

    @respx.mock
    def test_404_for_a_client_bc3_does_not_serve(self):
        respx.get(f"{BASE}/my/time_zone_suggestion.json").mock(return_value=httpx.Response(404))

        with pytest.raises(NotFoundError):
            _internal().get_time_zone_suggestion(device_time_zone_name="Etc/UTC")
