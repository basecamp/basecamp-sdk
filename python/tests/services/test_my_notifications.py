"""Tests for generated my_notifications service routes."""

from __future__ import annotations

import json
from pathlib import Path
from typing import NotRequired, get_type_hints

import httpx
import pytest
import respx

from basecamp import Client
from basecamp.errors import ForbiddenError
from basecamp.generated import types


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


def test_previewable_attachment_type_declares_what_basecamp_sends():
    hints = get_type_hints(types.PreviewableAttachment, include_extras=True)
    assert hints["caption"] == NotRequired[str | None]
    assert hints["byte_size"] == NotRequired[int]
    for key in ("download_url", "preview_url", "thumbnail_url", "attachable_sgid", "sgid", "status_url", "key"):
        assert hints[key] == NotRequired[str], key
    for key in ("previewable", "processing_preview"):
        assert hints[key] == NotRequired[bool], key


def test_notification_type_declares_an_optional_external_url():
    hints = get_type_hints(types.Notification, include_extras=True)
    assert hints["external_url"] == NotRequired[str | None]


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
    def test_get_my_notifications_passes_previewable_attachments_through(self):
        respx.get("https://3.basecampapi.com/12345/my/readings.json").mock(
            return_value=httpx.Response(200, json=json.loads(FIXTURE.read_text()))
        )

        c = Client(access_token="test-token")
        result = c.for_account("12345").my_notifications.get_my_notifications()
        c.close()

        logo, video = result["unreads"][0]["previewable_attachments"]
        assert (logo["caption"], logo["byte_size"], logo["previewable"]) == ("The new logo", 1281, True)
        assert logo["download_url"].endswith("/download/company-logo.png")
        assert logo["preview_url"].endswith("/previews/full")
        assert logo["thumbnail_url"].endswith("/previews/card")
        assert "processing_preview" not in logo
        assert video["caption"] is None
        assert video["processing_preview"] is True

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
    def test_link_announcement_keeps_its_external_url(self):
        fixture = json.loads(FIXTURE.read_text())
        respx.get("https://3.basecampapi.com/12345/my/readings.json").mock(
            return_value=httpx.Response(200, json=fixture)
        )
        respx.get("https://3.basecampapi.com/12345/my/readings/bubble_ups.json").mock(
            return_value=httpx.Response(200, json=fixture["bubble_ups"])
        )

        with Client(access_token="test-token") as c:
            service = c.for_account("12345").my_notifications
            lists = [service.get_my_notifications()["bubble_ups"], service.get_bubble_ups()]

        for message, link in lists:
            assert (link["type"], link["external_url"]) == ("Bulletin", "https://37signals.com/")
            assert "external_url" not in message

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


SETTINGS = "https://3.basecampapi.com/12345/my/notifications.json"
SNOOZE = "https://3.basecampapi.com/12345/my/notifications/snooze.json"


class TestSettings:
    @respx.mock
    def test_reads_them_with_no_snooze_running(self):
        respx.get(SETTINGS).mock(return_value=httpx.Response(200, json=_settings_fixture("settings.json")))

        settings = Client(access_token="t").for_account("12345").my_notifications.get_my_notification_settings()

        assert (settings["state"], settings["hide_badge_counts"], settings["sort_pings_first"]) == ("on", False, True)
        assert "refresh_at" not in settings

    @respx.mock
    def test_reads_when_a_snooze_ends(self):
        respx.get(SETTINGS).mock(return_value=httpx.Response(200, json=_settings_fixture("settings_snoozed.json")))

        settings = Client(access_token="t").for_account("12345").my_notifications.get_my_notification_settings()

        assert (settings["state"], settings["refresh_in"]) == ("snoozed", 5400)
        assert settings["refresh_at"] == "2026-12-01T15:30:00.000Z"

    @respx.mock
    def test_unauthorized(self):
        from basecamp.errors import AuthError

        respx.get(SETTINGS).mock(return_value=httpx.Response(401))

        with pytest.raises(AuthError):
            Client(access_token="t").for_account("12345").my_notifications.get_my_notification_settings()

    @respx.mock
    def test_update_bad_request(self):
        from basecamp.errors import ValidationError

        respx.put(SETTINGS).mock(return_value=httpx.Response(400, json={"status": 400, "error": "Bad Request"}))

        account = Client(access_token="t").for_account("12345")
        with pytest.raises(ValidationError) as caught:
            account.my_notifications.update_my_notification_settings(sort_pings_first=True)

        assert caught.value.http_status == 400

    @respx.mock
    def test_update_sends_false(self):
        route = respx.put(SETTINGS).mock(
            return_value=httpx.Response(200, json=_settings_fixture("settings_snoozed.json"))
        )

        account = Client(access_token="t").for_account("12345")
        settings = account.my_notifications.update_my_notification_settings(sort_pings_first=False)

        assert json.loads(route.calls.last.request.content) == {"sort_pings_first": False}
        assert settings["sort_pings_first"] is False

    @respx.mock
    def test_enable_posts_and_returns_the_settings(self):
        route = respx.post(SETTINGS).mock(return_value=httpx.Response(200, json=_settings_fixture("settings.json")))

        settings = Client(access_token="t").for_account("12345").my_notifications.enable_my_notifications()

        assert settings["state"] == "on"
        assert route.call_count == 1

    @respx.mock
    def test_disable_deletes_and_decodes_the_200_body(self):
        route = respx.delete(SETTINGS).mock(
            return_value=httpx.Response(200, json=_settings_fixture("settings_off.json"))
        )

        settings = Client(access_token="t").for_account("12345").my_notifications.disable_my_notifications()

        assert (settings["state"], settings["sort_pings_first"]) == ("off_by_choice", True)
        assert route.call_count == 1

    @respx.mock
    def test_enable_forbidden(self):
        from basecamp.errors import ForbiddenError

        respx.post(SETTINGS).mock(return_value=httpx.Response(403))

        with pytest.raises(ForbiddenError):
            Client(access_token="t").for_account("12345").my_notifications.enable_my_notifications()

    @respx.mock
    def test_disable_forbidden(self):
        from basecamp.errors import ForbiddenError

        respx.delete(SETTINGS).mock(return_value=httpx.Response(403))

        with pytest.raises(ForbiddenError):
            Client(access_token="t").for_account("12345").my_notifications.disable_my_notifications()

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_enable_and_disable(self):
        from basecamp import AsyncClient

        respx.post(SETTINGS).mock(return_value=httpx.Response(200, json=_settings_fixture("settings.json")))
        respx.delete(SETTINGS).mock(return_value=httpx.Response(200, json=_settings_fixture("settings_off.json")))

        notifications = AsyncClient(access_token="t").for_account("12345").my_notifications
        assert (await notifications.enable_my_notifications())["state"] == "on"
        assert (await notifications.disable_my_notifications())["state"] == "off_by_choice"

    @respx.mock
    @pytest.mark.parametrize("duration", [5400, 0])
    def test_snooze_sends_the_duration(self, duration):
        route = respx.put(SNOOZE).mock(
            return_value=httpx.Response(200, json=_settings_fixture("settings_snoozed.json"))
        )

        settings = (
            Client(access_token="t").for_account("12345").my_notifications.snooze_my_notifications(duration=duration)
        )

        assert json.loads(route.calls.last.request.content) == {"duration": duration}
        assert (settings["state"], settings["refresh_in"]) == ("snoozed", 5400)

    @respx.mock
    def test_snooze_forbidden(self):
        from basecamp.errors import ForbiddenError

        respx.put(SNOOZE).mock(return_value=httpx.Response(403))

        with pytest.raises(ForbiddenError):
            Client(access_token="t").for_account("12345").my_notifications.snooze_my_notifications(duration=3600)

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_snooze(self):
        from basecamp import AsyncClient

        route = respx.put(SNOOZE).mock(
            return_value=httpx.Response(200, json=_settings_fixture("settings_snoozed.json"))
        )

        notifications = AsyncClient(access_token="t").for_account("12345").my_notifications
        assert (await notifications.snooze_my_notifications(duration=3600))["state"] == "snoozed"
        assert json.loads(route.calls.last.request.content) == {"duration": 3600}

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_read_and_update(self):
        from basecamp import AsyncClient

        body = _settings_fixture("settings.json")
        respx.get(SETTINGS).mock(return_value=httpx.Response(200, json=body))
        respx.put(SETTINGS).mock(return_value=httpx.Response(200, json=body))

        notifications = AsyncClient(access_token="t").for_account("12345").my_notifications
        assert await notifications.get_my_notification_settings() == body
        assert await notifications.update_my_notification_settings(sort_pings_first=True) == body


class TestMyUnreads:
    @respx.mock
    def test_lists_what_is_unread(self):
        unreads = _settings_fixture("unreads.json")
        respx.get("https://3.basecampapi.com/12345/my/unreads.json").mock(
            return_value=httpx.Response(200, json=unreads)
        )

        assert Client(access_token="t").for_account("12345").my_notifications.get_my_unreads() == unreads

    @respx.mock
    def test_forbidden(self):
        respx.get("https://3.basecampapi.com/12345/my/unreads.json").mock(return_value=httpx.Response(403))

        with pytest.raises(ForbiddenError):
            Client(access_token="t").for_account("12345").my_notifications.get_my_unreads()


def _settings_fixture(name):
    path = Path(__file__).parents[3] / "spec" / "fixtures" / "my_notifications" / name
    return json.loads(path.read_text())
