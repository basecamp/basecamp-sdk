"""Tests for the generated comments service's content version."""

from __future__ import annotations

import json

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, ContentVersionConflictError

URL = "https://3.basecampapi.com/12345/comments/200.json"
STALE = {"error": "It changed.", "content_version": "1069479412"}


@respx.mock
def test_a_stale_update_raises_the_conflict_after_one_request():
    put = respx.put(URL).mock(return_value=httpx.Response(409, json=STALE))

    with pytest.raises(ContentVersionConflictError) as caught:
        Client(access_token="test-token").for_account("12345").comments.update(
            comment_id=200, content="new", content_version="1"
        )

    assert caught.value.content_version == "1069479412"
    assert put.call_count == 1
    assert json.loads(put.calls[0].request.content) == {"content": "new", "content_version": "1"}


@respx.mock
@pytest.mark.asyncio
async def test_async_twin():
    put = respx.put(URL).mock(return_value=httpx.Response(409, json=STALE))

    with pytest.raises(ContentVersionConflictError):
        await (
            AsyncClient(access_token="test-token")
            .for_account("12345")
            .comments.update(comment_id=200, content="new", content_version="1")
        )

    assert put.call_count == 1
