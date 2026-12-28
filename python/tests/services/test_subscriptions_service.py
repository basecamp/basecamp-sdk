"""Reading who is subscribed to a recording."""

from __future__ import annotations

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, NotFoundError

URL = "https://3.basecampapi.com/12345/recordings/100/subscription.json"
SECOND_PAGE = {"subscribed": True, "count": 51, "subscribers": [{"id": 51, "name": "User Fifty-One"}]}


@pytest.fixture
def account():
    return Client(access_token="test-token").for_account("12345")


@respx.mock
def test_get_asks_for_a_page_only_when_given_one(account):
    route = respx.get(URL).mock(return_value=httpx.Response(200, json=SECOND_PAGE))
    account.subscriptions.get(recording_id=100)
    result = account.subscriptions.get(recording_id=100, page=2)
    assert [call.request.url.query for call in route.calls] == [b"", b"page=2"]
    assert result["subscribers"][0]["name"] == "User Fifty-One"


@respx.mock
@pytest.mark.asyncio
async def test_get_reads_a_page_async():
    route = respx.get(URL, params={"page": "2"}).mock(return_value=httpx.Response(200, json=SECOND_PAGE))
    async with AsyncClient(access_token="test-token") as client:
        result = await client.for_account("12345").subscriptions.get(recording_id=100, page=2)
    assert route.called
    assert result["count"] == 51


@respx.mock
def test_get_maps_not_found(account):
    respx.get(URL).mock(return_value=httpx.Response(404))
    with pytest.raises(NotFoundError):
        account.subscriptions.get(recording_id=100)
