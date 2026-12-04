"""SPEC section 24 link siblings through the request executor (SPEC section 13).

A link sibling is its id method's own request with the link's URL in place of the
built path: the same `client.http` call, so an app executor receives it exactly as
it receives any generated operation, per-call request options included. A refused
link raises before that call and reaches no executor.
"""

from __future__ import annotations

import json

import httpx
import pytest
import respx

from basecamp import (
    AsyncClient,
    BasecampHooks,
    BookmarkLink,
    Client,
    Config,
    DefaultExecutor,
    ExecutorRequest,
    ExecutorResponse,
    RequestOptions,
    UnreadLink,
)
from basecamp.errors import UsageError
from basecamp.request_options import REQUEST_OPTIONS_EXTENSION

API = "https://3.basecampapi.com"
CONFIG = Config(base_url=API, max_retries=3, base_delay=0.001, max_jitter=0.0)
SGID = "BAh7BkkiCGdpZAY6BkVU--0a1b2c"
BOOKMARK = f"{API}/999/my/bookmarks/{SGID}.json"
# conformance/tests/links.json, "an encoded slash inside an sgid": the path as written.
ENCODED_SLASH_PATH = "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
KEY = object()


class Recording:
    """An app executor: records every request, answers each with `answer`."""

    def __init__(self, answer: ExecutorResponse) -> None:
        self.answer = answer
        self.requests: list[ExecutorRequest] = []

    def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        self.requests.append(request)
        return self.answer


class AsyncRecording(Recording):
    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:  # type: ignore[override]
        self.requests.append(request)
        return self.answer


class Operations(BasecampHooks):
    def __init__(self) -> None:
        self.started: list[object] = []

    def on_operation_start(self, info):
        self.started.append(info)


def _json(body: dict) -> ExecutorResponse:
    return ExecutorResponse(status=200, headers={"Content-Type": "application/json"}, body=json.dumps(body).encode())


def _options() -> RequestOptions:
    return RequestOptions(values={KEY: "probe"}, headers={"X-Trace": "link-1"})


class TestRequestOptionsReachTheExecutor:
    def test_a_get_sibling_hands_the_executor_the_calls_options(self):
        ex = Recording(_json({"bookmarked": True}))
        options = _options()

        result = (
            Client(executor=ex, config=CONFIG)
            .for_account("999")
            .bookmarks.get_bookmark_by_link(BookmarkLink(BOOKMARK), request_options=options)
        )

        assert result == {"bookmarked": True}
        [request] = ex.requests
        assert request.request_options is options
        assert request.request_options.values[KEY] == "probe"
        assert request.headers["X-Trace"] == "link-1"
        assert (request.method, request.url, request.operation_id) == ("GET", BOOKMARK, "GetBookmark")

    def test_a_write_sibling_carries_the_id_methods_retry_policy_and_options(self):
        ex = Recording(ExecutorResponse(status=204))
        account = Client(executor=ex, config=CONFIG).for_account("999")
        options = _options()

        account.bookmarks.delete_bookmark_by_link(BookmarkLink(BOOKMARK), request_options=options)
        account.bookmarks.delete_bookmark(recording_id=42, request_options=options)

        by_link, by_id = ex.requests
        assert by_link.request_options is options
        assert by_link.headers["X-Trace"] == "link-1"
        assert by_link.method == by_id.method == "DELETE"
        assert by_link.operation_id == by_id.operation_id == "DeleteBookmark"
        assert by_link.retry_policy == by_id.retry_policy
        assert by_link.idempotent == by_id.idempotent

    @pytest.mark.asyncio
    async def test_an_async_sibling_hands_the_executor_the_calls_options(self):
        ex = AsyncRecording(ExecutorResponse(status=204))
        options = _options()

        await (
            AsyncClient(executor=ex, config=CONFIG)
            .for_account("999")
            .bookmarks.delete_bookmark_by_link(BookmarkLink(BOOKMARK), request_options=options)
        )

        [request] = ex.requests
        assert request.request_options is options
        assert request.headers["X-Trace"] == "link-1"

    @respx.mock
    def test_the_default_stack_hands_its_transport_the_calls_options(self):
        route = respx.get(BOOKMARK).mock(return_value=httpx.Response(200, json={"bookmarked": False}))
        options = _options()

        Client(config=CONFIG, access_token="t").for_account("999").bookmarks.get_bookmark_by_link(
            BookmarkLink(BOOKMARK), request_options=options
        )

        sent = route.calls[0].request
        assert sent.extensions[REQUEST_OPTIONS_EXTENSION] is options
        assert sent.headers["X-Trace"] == "link-1"


REFUSED = [
    f"{API}/1234/my/bookmarks/{SGID}.json",  # another account
    f"https://evil.example.com/999/my/bookmarks/{SGID}.json",  # another origin
    f"{API}/999/buckets/5/recordings/42/subscription",  # another kind's path
    f"{API}/999/my/bookmarks/{SGID}.json?token=x",  # a query
]


class TestARefusedLinkReachesNoExecutor:
    @pytest.mark.parametrize("link", REFUSED)
    def test_sync(self, link):
        ex = Recording(ExecutorResponse(status=204))
        hooks = Operations()
        account = Client(executor=ex, config=CONFIG, hooks=hooks).for_account("999")

        with pytest.raises(UsageError):
            account.bookmarks.delete_bookmark_by_link(BookmarkLink(link), request_options=_options())

        assert ex.requests == []
        assert hooks.started == []

    @pytest.mark.asyncio
    @pytest.mark.parametrize("link", REFUSED)
    async def test_async(self, link):
        ex = AsyncRecording(ExecutorResponse(status=204))
        account = AsyncClient(executor=ex, config=CONFIG).for_account("999")

        with pytest.raises(UsageError):
            await account.bookmarks.delete_bookmark_by_link(BookmarkLink(link), request_options=_options())

        assert ex.requests == []


class TestTheLinksPathReachesTheExecutorAsWritten:
    def test_an_app_executor_receives_the_encoded_slash_byte_for_byte(self):
        ex = Recording(ExecutorResponse(status=200))

        Client(executor=ex, config=CONFIG).for_account("999").my_notifications.mark_readable_read_by_link(
            UnreadLink(f"{API}{ENCODED_SLASH_PATH}")
        )

        [request] = ex.requests
        assert request.method == "DELETE"
        assert request.url == f"{API}{ENCODED_SLASH_PATH}"

    @pytest.mark.asyncio
    async def test_an_async_app_executor_receives_it_byte_for_byte(self):
        ex = AsyncRecording(ExecutorResponse(status=200))

        await (
            AsyncClient(executor=ex, config=CONFIG)
            .for_account("999")
            .my_notifications.mark_readable_read_by_link(UnreadLink(f"{API}{ENCODED_SLASH_PATH}"))
        )

        assert ex.requests[0].url == f"{API}{ENCODED_SLASH_PATH}"

    def test_the_default_executor_sends_it_unchanged(self):
        # DefaultExecutor wrapped as an app executor: the client hands it the
        # request, and it sends that URL through httpx. respx stands in for
        # httpcore, so raw_path is the request target as sent.
        ex = DefaultExecutor(access_token="t", config=CONFIG)
        account = Client(executor=ex, config=CONFIG).for_account("999")

        with respx.mock() as router:
            route = router.route().mock(return_value=httpx.Response(200))
            account.my_notifications.mark_readable_read_by_link(UnreadLink(f"{API}{ENCODED_SLASH_PATH}"))

        sent = route.calls[0].request
        assert sent.url.raw_path == ENCODED_SLASH_PATH.encode()
        assert str(sent.url) == f"{API}{ENCODED_SLASH_PATH}"
