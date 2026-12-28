"""Tests for campfire line operations (sync + async)."""

from __future__ import annotations

import json

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.errors import ValidationError


def _line(line_id: int = 300, content: str = "Hello everyone!") -> dict:
    return {
        "id": line_id,
        "status": "active",
        "type": "Chat::Lines::Text",
        "content": content,
    }


class TestSyncCampfireLines:
    @respx.mock
    def test_create_line(self):
        route = respx.post("https://3.basecampapi.com/12345/chats/200/lines.json").mock(
            return_value=httpx.Response(201, json=_line(999, "New message"))
        )

        c = Client(access_token="test-token")
        line = c.for_account("12345").campfires.create_line(campfire_id=200, content="New message")
        c.close()

        assert route.called
        assert line["id"] == 999
        assert line["content"] == "New message"

    @respx.mock
    def test_create_reply_line(self):
        reply = {**_line(999, "Morning!"), "original_id": 300, "original": {"id": 300, "excerpt": "Hello"}}
        route = respx.post("https://3.basecampapi.com/12345/chats/200/lines.json").mock(
            return_value=httpx.Response(201, json=reply)
        )

        c = Client(access_token="test-token")
        line = c.for_account("12345").campfires.create_line(
            campfire_id=200, content="Morning!", original_id=300, excerpt="Hello", uuid="abc-123"
        )
        c.close()

        body = json.loads(route.calls.last.request.content)
        assert body == {"content": "Morning!", "original_id": 300, "excerpt": "Hello", "uuid": "abc-123"}
        assert line["original_id"] == 300
        assert line["original"]["excerpt"] == "Hello"

    @respx.mock
    def test_create_a_line_of_several_uploaded_files(self):
        route = respx.post("https://3.basecampapi.com/12345/chats/200/lines.json").mock(
            return_value=httpx.Response(201, json=_line(999))
        )
        gallery = {"type": "upload", "name": "2 images", "sgid": ["sgid-one", "sgid-two"]}

        with Client(access_token="test-token") as c:
            line = c.for_account("12345").campfires.create_line(campfire_id=200, **gallery)

        assert json.loads(route.calls.last.request.content) == gallery
        assert line["id"] == 999

    @respx.mock
    def test_a_chatbot_command_answers_no_line(self):
        route = respx.post("https://3.basecampapi.com/12345/chats/200/lines.json").mock(
            return_value=httpx.Response(202)
        )
        command = {
            "content": "!deploy beta",
            "type": "integration_command",
            "service_name": "deploy",
            "command": "beta",
        }

        with Client(access_token="test-token") as c:
            line = c.for_account("12345").campfires.create_line(campfire_id=200, **command)

        assert line is None
        assert json.loads(route.calls.last.request.content) == command

    @respx.mock
    def test_an_upload_carries_its_uuid(self):
        route = respx.post("https://3.basecampapi.com/12345/chats/200/uploads.json").mock(
            return_value=httpx.Response(201, json=_line(999))
        )
        upload = {"campfire_id": 200, "content": b"data", "content_type": "image/png", "name": "a.png"}

        with Client(access_token="test-token") as c:
            c.for_account("12345").campfires.create_upload(**upload, uuid="abc-123")
            c.for_account("12345").campfires.create_upload(**upload)

        assert [call.request.url.query for call in route.calls] == [b"name=a.png&uuid=abc-123", b"name=a.png"]

    @respx.mock
    def test_get_line(self):
        route = respx.get("https://3.basecampapi.com/12345/chats/200/lines/300.json").mock(
            return_value=httpx.Response(200, json=_line())
        )

        c = Client(access_token="test-token")
        line = c.for_account("12345").campfires.get_line(campfire_id=200, line_id=300)
        c.close()

        assert route.called
        assert line["id"] == 300

    @respx.mock
    def test_update_line(self):
        route = respx.put("https://3.basecampapi.com/12345/chats/200/lines/300.json").mock(
            return_value=httpx.Response(200, json=_line(300, "<div>Edited!</div>"))
        )

        c = Client(access_token="test-token")
        result = c.for_account("12345").campfires.update_line(campfire_id=200, line_id=300, content="Edited!")
        c.close()

        assert result["id"] == 300
        assert result["content"] == "<div>Edited!</div>"
        assert route.called
        body = json.loads(route.calls.last.request.content)
        assert body == {"content": "Edited!"}

    @respx.mock
    def test_update_line_validation_error(self):
        respx.put("https://3.basecampapi.com/12345/chats/200/lines/300.json").mock(
            return_value=httpx.Response(422, json={"error": "Unprocessable"})
        )

        c = Client(access_token="test-token")
        with pytest.raises(ValidationError):
            c.for_account("12345").campfires.update_line(campfire_id=200, line_id=300, content="Edited!")
        c.close()

    @respx.mock
    def test_delete_line(self):
        route = respx.delete("https://3.basecampapi.com/12345/chats/200/lines/300.json").mock(
            return_value=httpx.Response(204)
        )

        c = Client(access_token="test-token")
        result = c.for_account("12345").campfires.delete_line(campfire_id=200, line_id=300)
        c.close()

        assert result is None
        assert route.called


class TestSyncChatbots:
    @respx.mock
    def test_get_chatbot_as_non_admin_omits_both_admin_only_urls(self):
        # command_url and lines_url are admin-only in responses: a non-admin
        # requester gets neither key at all (absent, not null).
        route = respx.get("https://3.basecampapi.com/12345/buckets/100/chats/200/integrations/300.json").mock(
            return_value=httpx.Response(
                200,
                json={
                    "id": 300,
                    "created_at": "2022-11-22T08:25:04.466Z",
                    "updated_at": "2022-11-22T08:25:04.466Z",
                    "service_name": "Capistrano",
                    "url": "https://3.basecampapi.com/12345/buckets/100/chats/200/integrations/300.json",
                    "app_url": "https://3.basecamp.com/12345/buckets/100/chats/200/integrations/300",
                },
            )
        )

        c = Client(access_token="test-token")
        chatbot = c.for_account("12345").campfires.get_chatbot(bucket_id=100, campfire_id=200, chatbot_id=300)
        c.close()

        assert route.called
        assert chatbot["id"] == 300
        assert chatbot["service_name"] == "Capistrano"
        assert "command_url" not in chatbot
        assert "lines_url" not in chatbot


class TestAsyncCampfireLines:
    @pytest.mark.asyncio
    @respx.mock
    async def test_update_line(self):
        route = respx.put("https://3.basecampapi.com/12345/chats/200/lines/300.json").mock(
            return_value=httpx.Response(200, json=_line(300, "<div>Edited!</div>"))
        )

        c = AsyncClient(access_token="test-token")
        result = await c.for_account("12345").campfires.update_line(campfire_id=200, line_id=300, content="Edited!")
        await c.close()

        assert result["id"] == 300
        assert result["content"] == "<div>Edited!</div>"
        assert route.called
        body = json.loads(route.calls.last.request.content)
        assert body == {"content": "Edited!"}

    @pytest.mark.asyncio
    @respx.mock
    async def test_update_line_validation_error(self):
        respx.put("https://3.basecampapi.com/12345/chats/200/lines/300.json").mock(
            return_value=httpx.Response(422, json={"error": "Unprocessable"})
        )

        c = AsyncClient(access_token="test-token")
        with pytest.raises(ValidationError):
            await c.for_account("12345").campfires.update_line(campfire_id=200, line_id=300, content="Edited!")
        await c.close()
