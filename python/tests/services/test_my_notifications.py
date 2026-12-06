"""Tests for generated my_notifications service routes."""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import Client


def _bubble_ups() -> list[dict]:
    return [
        {
            "id": 2,
            "created_at": "2026-07-21T00:01:43.009Z",
            "updated_at": "2026-07-21T00:01:43.031Z",
            "section": "bubbles",
            "unread_count": 0,
            "read_at": "2026-07-21T00:01:43.031Z",
            "title": "We won Leto!",
            "type": "Message",
            "bucket_name": "The Leto Laptop",
        },
        {
            "id": 3,
            "created_at": "2026-07-21T00:02:00.000Z",
            "updated_at": "2026-07-21T00:02:00.000Z",
            "section": "bubbles",
            "unread_count": 1,
            "title": "Scheduled follow-up",
            "type": "Todo",
            "bubble_up_at": "2026-08-01T00:00:00Z",
        },
    ]


FIXTURE = Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "my_notifications" / "get.json"


class TestSyncMyNotifications:
    @respx.mock
    def test_get_my_notifications_passes_icon_type_and_ping_avatar_url_through(self):
        respx.get("https://3.basecampapi.com/12345/my/readings.json").mock(
            return_value=httpx.Response(200, json=json.loads(FIXTURE.read_text()))
        )

        c = Client(access_token="test-token")
        result = c.for_account("12345").my_notifications.get_my_notifications()
        c.close()

        message, event, direct, group = result["unreads"]
        assert message["icon_type"] == "message"
        assert "avatar_url" not in message
        assert (event["type"], event["icon_type"]) == ("Event", "todo_scheduled")
        assert direct["icon_type"] == "chat"
        assert direct["avatar_url"] == direct["participants"][0]["avatar_url"]
        assert group["named"] is True
        assert group["avatar_url"] == group["image_url"]

    @respx.mock
    def test_get_bubble_ups_returns_parsed_readings(self):
        route = respx.get("https://3.basecampapi.com/12345/my/readings/bubble_ups.json").mock(
            return_value=httpx.Response(200, json=_bubble_ups())
        )

        account = Client(access_token="test-token").for_account("12345")
        result = account.my_notifications.get_bubble_ups()

        assert route.called
        assert len(result) == 2
        assert result[0]["id"] == 2
        assert result[0]["title"] == "We won Leto!"
        assert result[0]["type"] == "Message"
        assert result[1]["bubble_up_at"] == "2026-08-01T00:00:00Z"

    @respx.mock
    def test_get_bubble_ups_propagates_not_found(self):
        respx.get("https://3.basecampapi.com/12345/my/readings/bubble_ups.json").mock(
            return_value=httpx.Response(404, json={"error": "Not found"})
        )

        from basecamp.errors import NotFoundError

        account = Client(access_token="test-token").for_account("12345")
        with pytest.raises(NotFoundError):
            account.my_notifications.get_bubble_ups()


UNREADS = "https://3.basecampapi.com/12345/my/unreads"
SGID = "BAh7BkkiCGdpZAY6BkVU--0a1b2c"


class TestMarkReadable:
    @respx.mock
    def test_mark_readable_unread_posts_and_accepts_an_empty_200(self):
        route = respx.post(f"{UNREADS}/{SGID}.json").mock(return_value=httpx.Response(200))

        account = Client(access_token="test-token").for_account("12345")
        assert account.my_notifications.mark_readable_unread(readable_sgid=SGID) is None
        assert route.call_count == 1

    @respx.mock
    def test_mark_readable_unread_not_found(self):
        from basecamp.errors import NotFoundError

        respx.post(f"{UNREADS}/{SGID}.json").mock(return_value=httpx.Response(404))

        account = Client(access_token="test-token").for_account("12345")
        with pytest.raises(NotFoundError):
            account.my_notifications.mark_readable_unread(readable_sgid=SGID)

    @respx.mock
    def test_mark_readable_read_deletes_and_accepts_an_empty_200(self):
        route = respx.delete(f"{UNREADS}/{SGID}.json").mock(return_value=httpx.Response(200))

        account = Client(access_token="test-token").for_account("12345")
        assert account.my_notifications.mark_readable_read(readable_sgid=SGID) is None
        assert route.call_count == 1

    @respx.mock
    def test_mark_readable_read_unauthorized(self):
        from basecamp.errors import AuthError

        respx.delete(f"{UNREADS}/{SGID}.json").mock(return_value=httpx.Response(401))

        account = Client(access_token="test-token").for_account("12345")
        with pytest.raises(AuthError):
            account.my_notifications.mark_readable_read(readable_sgid=SGID)

    @respx.mock
    def test_the_sgid_is_one_encoded_path_segment(self):
        route = respx.post(f"{UNREADS}/a%2Fb--c.json").mock(return_value=httpx.Response(200))

        account = Client(access_token="test-token").for_account("12345")
        account.my_notifications.mark_readable_unread(readable_sgid="a/b--c")
        assert route.call_count == 1

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_mark_readable_unread_and_read(self):
        from basecamp import AsyncClient

        unread = respx.post(f"{UNREADS}/{SGID}.json").mock(return_value=httpx.Response(200))
        read = respx.delete(f"{UNREADS}/{SGID}.json").mock(return_value=httpx.Response(200))

        account = AsyncClient(access_token="test-token").for_account("12345")
        await account.my_notifications.mark_readable_unread(readable_sgid=SGID)
        await account.my_notifications.mark_readable_read(readable_sgid=SGID)

        assert unread.call_count == 1 and read.call_count == 1
