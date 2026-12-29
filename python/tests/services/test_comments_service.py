"""Tests for the generated comments service: content versions and replies."""

from __future__ import annotations

import json

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, ContentVersionConflictError, NotFoundError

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


REPLIES_URL = "https://3.basecampapi.com/12345/recordings/100/comments.json"
REPLY = {"content": "Agreed", "original_id": 200, "excerpt": "ship it"}


@respx.mock
def test_a_reply_sends_the_original_and_the_excerpt():
    post = respx.post(REPLIES_URL).mock(return_value=httpx.Response(201, json={"id": 201, **REPLY}))

    comment = Client(access_token="test-token").for_account("12345").comments.create(recording_id=100, **REPLY)

    assert comment["original_id"] == 200
    assert json.loads(post.calls[0].request.content) == REPLY


@respx.mock
def test_a_reply_to_a_missing_comment_raises_not_found():
    respx.post(REPLIES_URL).mock(return_value=httpx.Response(404))

    with pytest.raises(NotFoundError):
        Client(access_token="test-token").for_account("12345").comments.create(
            recording_id=100, content="Agreed", original_id=200
        )
