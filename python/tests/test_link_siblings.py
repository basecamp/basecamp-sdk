"""SPEC section 24: the generated link siblings, sync and async.

Each sibling validates its link, then sends the operation's method to the link's
URL verbatim through the id-addressed method's own request path: the same hooks
(OperationInfo naming the operation), retry keyed by the operation id, error
mapping and decoding.
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from typing import Any

import httpx
import pytest
import respx

from basecamp import (
    AsyncClient,
    BasecampHooks,
    BookmarkLink,
    BubbleUpLink,
    Client,
    Config,
    StarLink,
    SubscriptionLink,
    SubtaskCompletionLink,
    TodoCompletionLink,
    UnreadLink,
)
from basecamp.errors import NotFoundError, UsageError

API = "https://3.basecampapi.com"
SGID = "BAh7BkkiCGdpZAY6BkVU--0a1b2c"


class Recorder(BasecampHooks):
    def __init__(self) -> None:
        self.events: list[tuple[str, Any]] = []

    def on_operation_start(self, info):
        self.events.append(("operation_start", info))

    def on_operation_end(self, info, result):
        self.events.append(("operation_end", (info, result)))

    def on_request_start(self, info):
        self.events.append(("request_start", info))

    def on_retry(self, info, attempt, error, delay):
        self.events.append(("retry", (info, attempt)))


def _config() -> Config:
    return Config(base_url=API, max_retries=3, base_delay=0.001, max_jitter=0.0)


@dataclass
class Case:
    service: str
    method: str
    operation: str  # the id-addressed method's name, which OperationInfo carries
    operation_id: str
    http: str
    link: Any
    kwargs: dict = field(default_factory=dict)
    body: Any = None
    status: int = 204
    response: Any = None


CASES = [
    Case(
        "bookmarks",
        "get_bookmark_by_link",
        "get_bookmark",
        "GetBookmark",
        "GET",
        BookmarkLink(f"{API}/999/my/bookmarks/{SGID}.json"),
        status=200,
        response={"bookmarked": True},
    ),
    Case(
        "bookmarks",
        "bookmark_readable_by_link",
        "bookmark_readable",
        "BookmarkReadable",
        "PUT",
        BookmarkLink(f"{API}/999/my/bookmarks/{SGID}.json"),
    ),
    Case(
        "bookmarks",
        "delete_bookmark_by_link",
        "delete_bookmark",
        "DeleteBookmark",
        "DELETE",
        BookmarkLink(f"{API}/999/my/bookmarks/{SGID}.json"),
    ),
    Case(
        "my_notifications",
        "mark_readable_unread_by_link",
        "mark_readable_unread",
        "MarkReadableUnread",
        "POST",
        UnreadLink(f"{API}/999/my/unreads/{SGID}.json"),
        status=200,
    ),
    Case(
        "my_notifications",
        "mark_readable_read_by_link",
        "mark_readable_read",
        "MarkReadableRead",
        "DELETE",
        UnreadLink(f"{API}/999/my/unreads/{SGID}.json"),
        status=200,
    ),
    Case(
        "bubble_ups",
        "get_bubble_up_by_link",
        "get_bubble_up",
        "GetBubbleUp",
        "GET",
        BubbleUpLink(f"{API}/999/buckets/5/recordings/42/bubble_up.json"),
        status=200,
        response={"bubbled": True, "bubble_up_at": None},
    ),
    Case(
        "bubble_ups",
        "create_bubble_up_by_link",
        "create_bubble_up",
        "CreateBubbleUp",
        "POST",
        BubbleUpLink(f"{API}/999/my/readings/77/bubble_up.json"),
        kwargs={"at": "tomorrow"},
        body={"at": "tomorrow"},
    ),
    Case(
        "bubble_ups",
        "delete_bubble_up_by_link",
        "delete_bubble_up",
        "DeleteBubbleUp",
        "DELETE",
        BubbleUpLink(f"{API}/999/buckets/5/recordings/42/bubble_up.json"),
    ),
    Case(
        "projects",
        "star_bucket_by_link",
        "star_bucket",
        "StarBucket",
        "POST",
        StarLink(f"{API}/999/buckets/5/stars.json"),
    ),
    Case(
        "projects",
        "unstar_bucket_by_link",
        "unstar_bucket",
        "UnstarBucket",
        "DELETE",
        StarLink(f"{API}/999/buckets/5/stars.json"),
    ),
    Case(
        "subscriptions",
        "get_by_link",
        "get",
        "GetSubscription",
        "GET",
        SubscriptionLink(f"{API}/999/buckets/5/recordings/42/subscription.json"),
        status=200,
        response={
            "subscribed": True,
            "count": 1,
            "url": f"{API}/999/buckets/5/recordings/42/subscription.json",
            "subscribers": [],
        },
    ),
    Case(
        "subscriptions",
        "subscribe_by_link",
        "subscribe",
        "Subscribe",
        "POST",
        SubscriptionLink(f"{API}/999/buckets/5/recordings/42/subscription"),
        status=200,
        response={"subscribed": True, "count": 1, "url": "u", "subscribers": []},
    ),
    Case(
        "subscriptions",
        "update_by_link",
        "update",
        "UpdateSubscription",
        "PUT",
        SubscriptionLink(f"{API}/999/buckets/5/recordings/42/subscription.json"),
        kwargs={"subscriptions": [1, 2], "unsubscriptions": [3]},
        body={"subscriptions": [1, 2], "unsubscriptions": [3]},
        status=200,
        response={"subscribed": False, "count": 2, "url": "u", "subscribers": []},
    ),
    Case(
        "subscriptions",
        "unsubscribe_by_link",
        "unsubscribe",
        "Unsubscribe",
        "DELETE",
        SubscriptionLink(f"{API}/999/buckets/5/recordings/42/subscription"),
    ),
    Case(
        "todos",
        "complete_by_link",
        "complete",
        "CompleteTodo",
        "POST",
        TodoCompletionLink(f"{API}/999/todos/456/completion.json"),
    ),
    Case(
        "todos",
        "uncomplete_by_link",
        "uncomplete",
        "UncompleteTodo",
        "DELETE",
        TodoCompletionLink(f"{API}/999/buckets/5/todos/456/completion.json"),
    ),
    Case(
        "subtasks",
        "complete_by_link",
        "complete",
        "CompleteSubtask",
        "POST",
        SubtaskCompletionLink(f"{API}/999/subtasks/9/completion.json"),
    ),
    Case(
        "subtasks",
        "uncomplete_by_link",
        "uncomplete",
        "UncompleteSubtask",
        "DELETE",
        SubtaskCompletionLink(f"{API}/999/subtasks/9/completion"),
    ),
]


def _ids(case: Case) -> str:
    return f"{case.service}.{case.method}"


def _response(case: Case) -> httpx.Response:
    if case.response is None:
        return httpx.Response(case.status)
    return httpx.Response(case.status, json=case.response)


def _check_request(case: Case, route: respx.Route) -> None:
    assert route.call_count == 1
    request = route.calls[0].request
    assert request.method == case.http
    assert str(request.url) == str(case.link)
    assert request.headers["authorization"] == "Bearer test-token"
    if case.body is None:
        assert request.content in (b"", b"{}")
    else:
        assert json.loads(request.content) == case.body


def _check_hooks(case: Case, recorder: Recorder) -> None:
    kinds = [kind for kind, _ in recorder.events]
    assert kinds == ["operation_start", "request_start", "operation_end"]
    info = recorder.events[0][1]
    assert info.operation == case.operation
    assert info.is_mutation is (case.http != "GET")
    assert info.project_id is None and info.resource_id is None
    assert recorder.events[1][1].url == str(case.link)
    assert recorder.events[2][1][1].error is None


def test_every_link_action_operation_has_a_case():
    spec = json.loads((__import__("pathlib").Path(__file__).parents[2] / "openapi.json").read_text(encoding="utf-8"))
    actions = {
        op["operationId"]
        for item in spec["paths"].values()
        for op in item.values()
        if isinstance(op, dict) and "x-basecamp-link-action" in op
    }
    assert {case.operation_id for case in CASES} == actions


@pytest.mark.parametrize("case", CASES, ids=_ids)
@respx.mock
def test_sync_sibling_sends_the_operation_to_the_link(case: Case):
    route = respx.route(method=case.http, url=str(case.link)).mock(return_value=_response(case))
    recorder = Recorder()
    account = Client(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    result = getattr(getattr(account, case.service), case.method)(case.link, **case.kwargs)

    _check_request(case, route)
    _check_hooks(case, recorder)
    if case.response is None:
        assert result is None
    else:
        assert result == case.response


@pytest.mark.parametrize("case", CASES, ids=_ids)
@pytest.mark.asyncio
@respx.mock
async def test_async_sibling_sends_the_operation_to_the_link(case: Case):
    route = respx.route(method=case.http, url=str(case.link)).mock(return_value=_response(case))
    recorder = Recorder()
    account = AsyncClient(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    result = await getattr(getattr(account, case.service), case.method)(link=case.link, **case.kwargs)

    _check_request(case, route)
    _check_hooks(case, recorder)
    if case.response is None:
        assert result is None
    else:
        assert result == case.response


@pytest.mark.parametrize(
    "link",
    [
        "https://evil.example.com/999/my/bookmarks/x.json",
        "/999/my/bookmarks/x.json",
        f"{API}/1234/my/bookmarks/x.json",
        f"{API}/999/my/unreads/x.json",
        "http://3.basecampapi.com/999/my/bookmarks/x.json",
        None,
    ],
)
def test_a_refused_link_sends_nothing_and_fires_no_hook(link):
    recorder = Recorder()
    account = Client(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    with respx.mock(assert_all_called=False) as router:
        route = router.route().mock(return_value=httpx.Response(204))
        with pytest.raises(UsageError) as info:
            account.bookmarks.delete_bookmark_by_link(link)

    assert info.value.code == "usage"
    assert route.call_count == 0
    assert recorder.events == []


@pytest.mark.asyncio
async def test_async_refusal_sends_nothing_and_fires_no_hook():
    recorder = Recorder()
    account = AsyncClient(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    with respx.mock(assert_all_called=False) as router:
        route = router.route().mock(return_value=httpx.Response(204))
        with pytest.raises(UsageError):
            await account.my_notifications.mark_readable_read_by_link(UnreadLink(f"{API}/999/my/bookmarks/x.json"))

    assert route.call_count == 0
    assert recorder.events == []


@pytest.mark.parametrize(
    ("method", "http"),
    [("get_bookmark_by_link", "GET"), ("delete_bookmark_by_link", "DELETE")],
)
@respx.mock
def test_a_503_retries_to_the_same_link(method, http):
    link = f"{API}/999/my/bookmarks/{SGID}.json"
    route = respx.route(method=http, url=link).mock(
        side_effect=[
            httpx.Response(503),
            httpx.Response(200, json={"bookmarked": False}) if http == "GET" else httpx.Response(204),
        ]
    )
    recorder = Recorder()
    account = Client(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    getattr(account.bookmarks, method)(BookmarkLink(link))

    assert route.call_count == 2
    assert [str(call.request.url) for call in route.calls] == [link, link]
    retries = [payload for kind, payload in recorder.events if kind == "retry"]
    assert len(retries) == 1 and retries[0][0].url == link


@pytest.mark.asyncio
@respx.mock
async def test_async_503_retries_to_the_same_link():
    link = f"{API}/999/todos/456/completion.json"
    route = respx.post(link).mock(side_effect=[httpx.Response(503), httpx.Response(204)])
    account = AsyncClient(config=_config(), access_token="test-token").for_account("999")

    await account.todos.complete_by_link(TodoCompletionLink(link))

    assert [str(call.request.url) for call in route.calls] == [link, link]


@respx.mock
def test_the_retry_budget_is_the_operations():
    # Subscribe declares retry.max 2: the link sibling honours the operation's ceiling, not just the client's 3.
    link = f"{API}/999/buckets/5/recordings/42/subscription.json"
    route = respx.post(link).mock(return_value=httpx.Response(503))
    account = Client(config=_config(), access_token="test-token").for_account("999")

    with pytest.raises(Exception):  # noqa: B017 - the exhausted 503's mapped error
        account.subscriptions.subscribe_by_link(SubscriptionLink(link))

    assert route.call_count == 2


def test_a_link_carrying_a_query_is_refused_before_sending():
    account = Client(config=_config(), access_token="test-token").for_account("999")

    with respx.mock(assert_all_called=False) as router:
        route = router.route().mock(return_value=httpx.Response(200, json={"bookmarked": True}))
        with pytest.raises(UsageError, match="query"):
            account.bookmarks.get_bookmark_by_link(BookmarkLink(f"{API}/999/my/bookmarks/{SGID}?a=1"))

    assert route.call_count == 0


@respx.mock
def test_the_link_is_sent_as_given_and_nothing_is_appended():
    link = f"{API}/999/my/bookmarks/{SGID}"
    route = respx.get(link).mock(return_value=httpx.Response(200, json={"bookmarked": True}))
    account = Client(config=_config(), access_token="test-token").for_account("999")

    account.bookmarks.get_bookmark_by_link(BookmarkLink(link))

    assert route.calls[0].request.url.raw_path == f"/999/my/bookmarks/{SGID}".encode()


@respx.mock
def test_an_app_host_link_is_sent_to_the_api_origin():
    route = respx.delete(f"{API}/999/buckets/5/recordings/42/subscription").mock(return_value=httpx.Response(204))
    account = Client(config=_config(), access_token="test-token").for_account("999")

    account.subscriptions.unsubscribe_by_link(
        SubscriptionLink("https://app.basecamp.com/999/buckets/5/recordings/42/subscription")
    )

    assert route.call_count == 1
    assert route.calls[0].request.url.host == "3.basecampapi.com"


@respx.mock
def test_an_error_maps_like_the_operations():
    link = f"{API}/999/todos/456/completion.json"
    respx.post(link).mock(return_value=httpx.Response(404, json={"error": "Not found"}))
    recorder = Recorder()
    account = Client(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    with pytest.raises(NotFoundError) as info:
        account.todos.complete_by_link(TodoCompletionLink(link))

    assert info.value.code == "not_found"
    end = [payload for kind, payload in recorder.events if kind == "operation_end"]
    assert end[0][0].operation == "complete" and end[0][1].error is info.value


@respx.mock
def test_a_localhost_base_sends_to_its_own_origin():
    base = "http://localhost:3000"
    link = f"{base}/999/subtasks/9/completion.json"
    route = respx.post(link).mock(return_value=httpx.Response(204))
    account = Client(config=Config(base_url=base), access_token="test-token").for_account("999")

    account.subtasks.complete_by_link(SubtaskCompletionLink(link))

    assert route.call_count == 1


def test_userinfo_never_replaces_the_clients_credentials():
    account = Client(config=_config(), access_token="test-token").for_account("999")

    with respx.mock(assert_all_called=False) as router:
        route = router.route().mock(return_value=httpx.Response(204))
        with pytest.raises(UsageError, match="userinfo"):
            account.bookmarks.delete_bookmark_by_link(
                BookmarkLink(f"https://u:p@3.basecampapi.com/999/my/bookmarks/{SGID}")
            )

    assert route.call_count == 0


@respx.mock
def test_the_account_is_the_account_clients():
    link = f"{API}/999/buckets/5/stars.json"
    client = Client(config=_config(), access_token="test-token")

    with pytest.raises(UsageError, match="account 12345"):
        client.for_account("12345").projects.star_bucket_by_link(StarLink(link))


ENCODED_SLASH_PATH = "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"


def test_an_encoded_slash_in_an_sgid_reaches_the_wire_unchanged():
    # respx stands in for httpcore, so raw_path is the request target as sent:
    # neither decoded to "/" nor double-encoded to %252F.
    account = Client(config=_config(), access_token="test-token").for_account("999")

    with respx.mock() as router:
        route = router.route().mock(return_value=httpx.Response(200))
        account.my_notifications.mark_readable_read_by_link(UnreadLink(f"{API}{ENCODED_SLASH_PATH}"))

    request = route.calls[0].request
    assert request.method == "DELETE"
    assert request.url.raw_path == ENCODED_SLASH_PATH.encode()
    assert str(request.url) == f"{API}{ENCODED_SLASH_PATH}"


@pytest.mark.asyncio
async def test_an_encoded_slash_in_an_sgid_reaches_the_wire_unchanged_async():
    account = AsyncClient(config=_config(), access_token="test-token").for_account("999")

    with respx.mock() as router:
        route = router.route().mock(return_value=httpx.Response(200))
        await account.my_notifications.mark_readable_read_by_link(UnreadLink(f"{API}{ENCODED_SLASH_PATH}"))

    assert route.calls[0].request.url.raw_path == ENCODED_SLASH_PATH.encode()


SECRET = "s3cr3t"
SECRET_LINKS = [
    f"https://user:{SECRET}@3.basecampapi.com/999/my/bookmarks/x.json",
    f"{API}/999/my/bookmarks/x.json?token={SECRET}",
]


def _chain(error: BaseException) -> list[BaseException]:
    seen: list[BaseException] = []
    node: BaseException | None = error
    while node is not None and node not in seen:
        seen.append(node)
        node = node.__cause__ or node.__context__
    return seen


def _assert_secret_absent(error: BaseException) -> None:
    for exc in _chain(error):
        assert SECRET not in str(exc)
        assert SECRET not in repr(exc.args)
        assert all(SECRET not in str(v) for v in vars(exc).values())


@pytest.mark.parametrize("link", SECRET_LINKS)
def test_a_refusal_never_shows_a_credential_from_the_link(link):
    recorder = Recorder()
    account = Client(config=_config(), access_token="test-token", hooks=recorder).for_account("999")

    with respx.mock(assert_all_called=False) as router:
        route = router.route().mock(return_value=httpx.Response(200, json={"bookmarked": True}))
        with pytest.raises(UsageError) as info:
            account.bookmarks.delete_bookmark_by_link(BookmarkLink(link))

    assert info.value.code == "usage"
    assert route.call_count == 0
    assert recorder.events == []
    _assert_secret_absent(info.value)


@pytest.mark.asyncio
@pytest.mark.parametrize("link", SECRET_LINKS)
async def test_a_refusal_never_shows_a_credential_from_the_link_async(link):
    account = AsyncClient(config=_config(), access_token="test-token").for_account("999")

    with respx.mock(assert_all_called=False) as router:
        route = router.route().mock(return_value=httpx.Response(200, json={"bookmarked": True}))
        with pytest.raises(UsageError) as info:
            await account.bookmarks.delete_bookmark_by_link(BookmarkLink(link))

    assert route.call_count == 0
    _assert_secret_absent(info.value)
