"""Tests for the messages.create and messages.update request bodies.

visible_to_clients is tri-state: unset omits the key (``_compact`` drops None),
true/false are sent verbatim. An explicit false must reach the wire. The shared
generator carries this field on all six create ops; this messages coverage stands
in for the other five ops.

An update's category_id is clearable: unset leaves the category, an id sets it,
and "" removes it (SPEC.md section 18). None is dropped, never sent as null.
"""

from __future__ import annotations

import json

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client

CREATE_URL = "https://3.basecampapi.com/12345/message_boards/456/messages.json"
UPDATE_URL = "https://3.basecampapi.com/12345/messages/789.json"

CATEGORY_WRITES = [
    pytest.param({}, {}, id="leave"),
    pytest.param({"category_id": 7}, {"category_id": 7}, id="set"),
    pytest.param({"category_id": ""}, {"category_id": ""}, id="clear"),
]


def _sent_body(route) -> dict:
    return json.loads(route.calls[-1].request.content)


@respx.mock
def test_create_omits_visible_to_clients_when_unset():
    route = respx.post(CREATE_URL).mock(return_value=httpx.Response(201, json={"id": 99}))

    account = Client(access_token="test-token").for_account("12345")
    account.messages.create(board_id=456, subject="Test")

    assert "visible_to_clients" not in _sent_body(route)


@respx.mock
def test_create_sends_visible_to_clients_true():
    route = respx.post(CREATE_URL).mock(return_value=httpx.Response(201, json={"id": 99}))

    account = Client(access_token="test-token").for_account("12345")
    account.messages.create(board_id=456, subject="Test", visible_to_clients=True)

    assert _sent_body(route)["visible_to_clients"] is True


@respx.mock
def test_create_sends_visible_to_clients_false():
    route = respx.post(CREATE_URL).mock(return_value=httpx.Response(201, json={"id": 99}))

    account = Client(access_token="test-token").for_account("12345")
    account.messages.create(board_id=456, subject="Test", visible_to_clients=False)

    body = _sent_body(route)
    assert "visible_to_clients" in body
    assert body["visible_to_clients"] is False


@respx.mock
@pytest.mark.parametrize(("category", "sent"), CATEGORY_WRITES)
def test_update_leaves_sets_or_clears_the_category(category, sent):
    route = respx.put(UPDATE_URL).mock(return_value=httpx.Response(200, json={"id": 789}))

    account = Client(access_token="test-token").for_account("12345")
    account.messages.update(message_id=789, subject="Updated", **category)

    assert _sent_body(route) == {"subject": "Updated", **sent}


@respx.mock
@pytest.mark.asyncio
@pytest.mark.parametrize(("category", "sent"), CATEGORY_WRITES)
async def test_async_update_leaves_sets_or_clears_the_category(category, sent):
    route = respx.put(UPDATE_URL).mock(return_value=httpx.Response(200, json={"id": 789}))

    async with AsyncClient(access_token="test-token") as client:
        await client.for_account("12345").messages.update(message_id=789, subject="Updated", **category)

    assert _sent_body(route) == {"subject": "Updated", **sent}
