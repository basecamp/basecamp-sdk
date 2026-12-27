"""Idempotency keys (SPEC section 13 "Idempotency Keys"): what the fixtures can't reach.

idempotency_key.json runs one call at a time on the sync default stack. These
cover the UUIDv7 layout against an injected clock, the 401 replay, support
shared by account clients and not set from another origin, the probe's
headers, the app executor (sync and async), and the async stack.
"""

from __future__ import annotations

import json
import re
import time

import httpx
import pytest
import respx

import basecamp
from basecamp import (
    AsyncClient,
    AsyncDefaultExecutor,
    Client,
    Config,
    DefaultExecutor,
    ExecutorRequest,
    ExecutorResponse,
    ExecutorTimeout,
    OutcomeUnknownError,
    RequestBody,
    RequestOptions,
    RetryPolicy,
)
from basecamp._consistency import mint_idempotency_key
from basecamp.auth import StaticTokenProvider
from basecamp.errors import (
    ApiError,
    BasecampError,
    ErrorCode,
    ExitCode,
    NetworkError,
    NotFoundError,
    UsageError,
    ValidationError,
)

BASE = "https://3.basecampapi.com"
PROJECT = f"{BASE}/999/projects/12345.json"
TODOS = f"{BASE}/999/todolists/67890/todos.json"
PROFILE = f"{BASE}/999/my/profile.json"
FOREIGN = "https://storage.example.net"
PROJECT_BODY = {
    "id": 12345,
    "status": "active",
    "created_at": "2025-01-01T00:00:00Z",
    "updated_at": "2025-01-01T00:00:00Z",
    "name": "P",
    "url": PROJECT,
    "app_url": "https://3.basecamp.com/999/projects/12345",
}
PROFILE_BODY = {
    "id": 1,
    "name": "Test User",
    "created_at": "2025-01-01T00:00:00Z",
    "updated_at": "2025-01-01T00:00:00Z",
}
TODO_BODY = {"id": 111, "content": "New todo"}
V7 = re.compile(r'"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"')
HONOURED = {"Idempotency-Key-Honored": "?1"}
CALLER_KEY = '"00000000-0000-7000-8000-000000000001"'
OTHER_KEY = '"00000000-0000-7000-8000-0000000000ff"'
CACHE_ONLY = RequestOptions(headers={"Cache-Control": "only-if-cached"})
CACHE_ONLY_BY_CONFIGURE = RequestOptions(configure=lambda r: r.headers.__setitem__("Cache-Control", "only-if-cached"))


def config(**overrides) -> Config:
    return Config(base_url=BASE, base_delay=0.001, max_jitter=0.0, **overrides)


def client(**overrides) -> Client:
    return Client(access_token="t", config=config(**overrides))


def aclient(**overrides) -> AsyncClient:
    return AsyncClient(access_token="t", config=config(**overrides))


def created(headers=None) -> httpx.Response:
    return httpx.Response(201, json=TODO_BODY, headers=headers or {})


def project(headers=None, status=200) -> httpx.Response:
    return httpx.Response(status, json=PROJECT_BODY, headers=headers or {})


def refusal(status: int, code: str, headers=None) -> httpx.Response:
    return httpx.Response(status, json={"error": "Idempotency refusal", "code": code}, headers=headers or {})


def lost() -> httpx.ReadError:
    """A response lost after the request was sent."""
    return httpx.ReadError("connection reset after the request was sent")


def keys(route) -> list[str | None]:
    return [call.request.headers.get("idempotency-key") for call in route.calls]


def honour(c) -> None:
    """Makes the client's origin honoured, through a read on account 999."""
    with respx.mock:
        respx.get(PROJECT).mock(return_value=project(HONOURED))
        c.for_account(999).projects.get(project_id=12345)


async def ahonour(c) -> None:
    with respx.mock:
        respx.get(PROJECT).mock(return_value=project(HONOURED))
        await c.for_account(999).projects.get(project_id=12345)


class _RefreshableProvider(StaticTokenProvider):
    refreshable = True

    def __init__(self) -> None:
        super().__init__("t")
        self.refreshes = 0

    def refresh(self) -> bool:
        self.refreshes += 1
        return True


class _AsyncRefreshableProvider:
    refreshable = True

    def __init__(self) -> None:
        self.refreshes = 0

    async def access_token(self) -> str:
        return "t"

    async def refresh(self) -> bool:
        self.refreshes += 1
        return True


class Recording:
    def __init__(self, *answers) -> None:
        self.answers = list(answers)
        self.requests: list[ExecutorRequest] = []

    def _next(self, request: ExecutorRequest) -> ExecutorResponse:
        self.requests.append(request)
        answer = self.answers.pop(0) if len(self.answers) > 1 else self.answers[0]
        if isinstance(answer, BaseException):
            raise answer
        return answer(request) if callable(answer) else answer

    def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        return self._next(request)


class AsyncRecording(Recording):
    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:  # type: ignore[override]
        return self._next(request)


def reply(body, status=200, headers=None, url=None) -> ExecutorResponse:
    return ExecutorResponse(
        status=status,
        headers={"Content-Type": "application/json", **(headers or {})},
        body=json.dumps(body).encode(),
        url=url,
    )


def sent_key(request: ExecutorRequest) -> str | None:
    for name, value in request.headers.items():
        if name.lower() == "idempotency-key":
            return value
    return None


# -- the key ---------------------------------------------------------------------


class TestMintedKey:
    def test_the_layout_is_a_quoted_lowercase_uuid7_whose_first_48_bits_are_the_clock_in_ms(self):
        ms = 1_700_000_000_123
        for fill in (b"\x00", b"\xff", b"\x5a"):
            key = mint_idempotency_key(clock=lambda: ms / 1000, random_bytes=lambda n, fill=fill: fill * n)
            assert V7.fullmatch(key), key
            digits = key.strip('"').replace("-", "")
            assert int(digits[:12], 16) == ms
            assert digits[12] == "7"
            assert int(digits[16], 16) >> 2 == 0b10
        # The random bits are the random source's, around version and variant.
        zeros = mint_idempotency_key(clock=lambda: 0.0, random_bytes=lambda n: b"\x00" * n)
        assert zeros == '"00000000-0000-7000-8000-000000000000"'
        ones = mint_idempotency_key(clock=lambda: 0.0, random_bytes=lambda n: b"\xff" * n)
        assert ones == '"00000000-0000-7fff-bfff-ffffffffffff"'

    def test_the_random_source_is_asked_for_ten_bytes(self):
        asked: list[int] = []
        mint_idempotency_key(clock=lambda: 1.0, random_bytes=lambda n: asked.append(n) or b"\x01" * n)
        assert asked == [10]

    @respx.mock
    def test_a_create_mints_one_at_its_first_send_new_per_call(self):
        route = respx.post(TODOS).mock(return_value=created())
        todos = client().for_account(999).todos
        before = int(time.time() * 1000)
        todos.create(todolist_id=67890, content="a")
        todos.create(todolist_id=67890, content="b")
        after = int(time.time() * 1000)
        sent = keys(route)
        assert all(V7.fullmatch(k or "") for k in sent), sent
        assert sent[0] != sent[1]
        for k in sent:
            assert before <= int(k.strip('"').replace("-", "")[:12], 16) <= after  # type: ignore[union-attr]

    @respx.mock
    def test_a_put_and_an_idempotent_post_carry_none(self):
        put = respx.put(PROJECT).mock(return_value=project())
        complete = respx.post(f"{BASE}/999/todos/111/completion.json").mock(return_value=httpx.Response(204))
        account = client().for_account(999)
        account.projects.update(project_id=12345, name="x")
        account.todos.complete(todo_id=111)
        assert keys(put) == [None] and keys(complete) == [None]

    @respx.mock
    def test_a_create_the_app_names_itself_is_keyed_and_an_unnamed_post_is_not(self):
        widgets = f"{BASE}/999/widgets.json"
        route = respx.post(widgets).mock(return_value=httpx.Response(201, json={}))
        c = client()
        c.http.post(widgets, json_body={}, operation="CreateWidget")
        c.http.post(widgets, json_body={})
        named, unnamed = keys(route)
        assert V7.fullmatch(named or "") and unnamed is None


class TestOneKeyPerCall:
    @respx.mock
    def test_across_a_401_replay_while_support_is_unknown(self):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config())
        route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), created()])
        c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert provider.refreshes == 1
        sent = keys(route)
        assert len(sent) == 2 and sent[0] == sent[1] and V7.fullmatch(sent[0] or "")

    @respx.mock
    def test_the_401_replay_is_not_spent_from_a_cap_of_one(self):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config(max_retries=1))
        route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), created()])
        c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 2 and provider.refreshes == 1

    def test_across_a_401_replay_and_retries_on_an_honoured_origin(self):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config(max_retries=5))
        honour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), lost(), created()])
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert provider.refreshes == 1
        # CreateTodo declares retry.max 3: the 401 replay spends one of them.
        assert route.call_count == 3 and len(set(keys(route))) == 1

    def test_a_callers_key_is_sent_as_given_on_every_attempt(self):
        c = client()
        honour(c)
        bare = "00000000-0000-4000-8000-000000000002"
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(503), created()])
            c.for_account(999).todos.create(
                todolist_id=67890, content="a", request_options=RequestOptions(headers={"Idempotency-Key": bare})
            )
        assert [call.request.headers.get_list("idempotency-key") for call in route.calls] == [[bare]] * 2

    @pytest.mark.parametrize("bad", ["", "x" * 258, '"' + "x" * 256 + '"', "kéy", "k\x7fy", "k\x01y"])
    def test_a_callers_key_no_header_can_carry_is_refused(self, bad):
        with pytest.raises(UsageError) as raised:
            RequestOptions(headers={"Idempotency-Key": bad})
        assert bad == "" or bad not in str(raised.value)  # the key is not echoed

    @pytest.mark.parametrize(
        "good", ["00000000-0000-4000-8000-000000000002", '"k"', "x" * 257, '"' + "x" * 255 + '"', '"a\\b"', "a b ~"]
    )
    def test_a_callers_key_is_taken_bare_or_quoted(self, good):
        assert RequestOptions(headers={"idempotency-key": good}).headers["idempotency-key"] == good


# -- support, per origin ------------------------------------------------------------


class TestSupport:
    def test_starts_unknown_and_an_advertising_answer_at_any_status_makes_it_honoured(self):
        c = client()
        assert c.http._consistency.support == "unknown"
        with respx.mock:
            respx.get(PROJECT).mock(return_value=httpx.Response(404, headers=HONOURED))
            with pytest.raises(NotFoundError):
                c.for_account(999).projects.get(project_id=12345)
        assert c.http._consistency.support == "honoured"

    def test_a_2xx_without_the_header_withdraws_it_and_an_error_without_it_does_not(self):
        c = client()
        honour(c)
        with respx.mock:
            respx.get(PROJECT).mock(side_effect=[httpx.Response(404), project()])
            with pytest.raises(NotFoundError):
                c.for_account(999).projects.get(project_id=12345)
            assert c.http._consistency.support == "honoured"
            c.for_account(999).projects.get(project_id=12345)
        assert c.http._consistency.support == "not_honoured"

    def test_a_repeated_header_is_not_the_structured_true(self):
        c = client()
        with respx.mock:
            respx.get(PROJECT).mock(
                return_value=httpx.Response(
                    200,
                    json=PROJECT_BODY,
                    headers=[("Idempotency-Key-Honored", "?1"), ("Idempotency-Key-Honored", "?1")],
                )
            )
            c.for_account(999).projects.get(project_id=12345)
        assert c.http._consistency.support == "not_honoured"

    def test_a_304_sets_honoured_and_a_304_without_the_header_withdraws_nothing(self):
        c = client()
        with respx.mock:
            respx.get(PROJECT).mock(side_effect=[httpx.Response(304, headers=HONOURED), httpx.Response(304)])
            for _ in range(2):
                with pytest.raises(ApiError):
                    c.for_account(999).projects.get(project_id=12345)
                assert c.http._consistency.support == "honoured"

    def test_shared_by_account_clients_and_not_by_another_client(self):
        c = client()
        honour(c)  # through account 999
        with respx.mock:
            route = respx.post(f"{BASE}/2/todolists/67890/todos.json").mock(
                side_effect=[httpx.Response(503), created(), httpx.Response(503)]
            )
            c.for_account(2).todos.create(todolist_id=67890, content="retried")
            assert route.call_count == 2
            with pytest.raises(ApiError):
                client().for_account(2).todos.create(todolist_id=67890, content="once")
            assert route.call_count == 3

    def test_not_set_from_another_origin(self):
        ex = Recording(reply(PROJECT_BODY, headers=HONOURED, url=f"{FOREIGN}/x"))
        c = Client(executor=ex, config=config())
        c.for_account(999).projects.get(project_id=12345)
        assert c.http._consistency.support == "unknown"
        # A foreign 2xx without the header withdraws nothing either.
        c.http._consistency.observe(200, HONOURED)
        ex.answers = [reply(PROJECT_BODY, url=f"{FOREIGN}/x")]
        c.for_account(999).projects.get(project_id=12345)
        assert c.http._consistency.support == "honoured"

    def test_a_revalidated_2xx_from_an_executor_withdraws_nothing(self):
        def answer(request):
            return ExecutorResponse(
                status=200,
                headers={"Content-Type": "application/json"},
                body=json.dumps(PROJECT_BODY).encode(),
                not_modified=True,
            )

        c = Client(executor=Recording(answer), config=config())
        c.http._consistency.observe(200, HONOURED)
        c.for_account(999).projects.get(project_id=12345)
        assert c.http._consistency.support == "honoured"

    def test_a_2xx_withdrawal_mid_call_stops_the_retries(self):
        c = client()
        honour(c)

        def withdraw_then_fail(request):
            c.http._consistency.observe(200, {})
            return httpx.Response(503)

        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=withdraw_then_fail)
            with pytest.raises(ApiError):
                c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 1

    # A cache-only answer (the request as sent carries only-if-cached) came
    # from a store, not the origin: an old response's headers there neither
    # grant nor withdraw support.

    @pytest.mark.parametrize("cache_only", [CACHE_ONLY, CACHE_ONLY_BY_CONFIGURE], ids=["header", "configure"])
    def test_a_cache_only_answer_says_nothing_about_support(self, cache_only):
        c = client()
        with respx.mock:
            respx.get(PROJECT).mock(return_value=project(HONOURED))
            c.for_account(999).projects.get(project_id=12345, request_options=cache_only)
        assert c.http._consistency.support == "unknown"
        honour(c)
        with respx.mock:
            respx.get(PROJECT).mock(return_value=project())
            c.for_account(999).projects.get(project_id=12345, request_options=cache_only)
        assert c.http._consistency.support == "honoured"

    @pytest.mark.asyncio
    @pytest.mark.parametrize("cache_only", [CACHE_ONLY, CACHE_ONLY_BY_CONFIGURE], ids=["header", "configure"])
    async def test_async_a_cache_only_answer_says_nothing_about_support(self, cache_only):
        c = aclient()
        with respx.mock:
            respx.get(PROJECT).mock(return_value=project(HONOURED))
            await c.for_account(999).projects.get(project_id=12345, request_options=cache_only)
        assert c.http._consistency.support == "unknown"
        await ahonour(c)
        with respx.mock:
            respx.get(PROJECT).mock(return_value=project())
            await c.for_account(999).projects.get(project_id=12345, request_options=cache_only)
        assert c.http._consistency.support == "honoured"

    def test_an_executors_cache_only_answer_says_nothing_about_support(self):
        ex = Recording(reply(PROJECT_BODY, headers=HONOURED))
        c = Client(executor=ex, config=config())
        c.for_account(999).projects.get(project_id=12345, request_options=CACHE_ONLY)
        assert c.http._consistency.support == "unknown"
        c.http._consistency.observe(200, HONOURED)
        ex.answers = [reply(PROJECT_BODY)]
        c.for_account(999).projects.get(project_id=12345, request_options=CACHE_ONLY)
        assert c.http._consistency.support == "honoured"

    @pytest.mark.asyncio
    async def test_async_an_executors_cache_only_answer_says_nothing_about_support(self):
        ex = AsyncRecording(reply(PROJECT_BODY, headers=HONOURED))
        c = AsyncClient(executor=ex, config=config())
        await c.for_account(999).projects.get(project_id=12345, request_options=CACHE_ONLY)
        assert c.http._consistency.support == "unknown"
        c.http._consistency.observe(200, HONOURED)
        ex.answers = [reply(PROJECT_BODY)]
        await c.for_account(999).projects.get(project_id=12345, request_options=CACHE_ONLY)
        assert c.http._consistency.support == "honoured"

    def test_not_modified_on_a_write_is_ignored_and_its_2xx_withdraws(self):
        # The executor's notModified is read only on a GET answered 2xx: a
        # create's 2xx claiming it is still a live answer without the header.
        def answer(request):
            return ExecutorResponse(
                status=201,
                headers={"Content-Type": "application/json"},
                body=json.dumps(TODO_BODY).encode(),
                not_modified=True,
            )

        c = Client(executor=Recording(answer), config=config())
        c.http._consistency.observe(200, HONOURED)
        c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert c.http._consistency.support == "not_honoured"


# -- the probe ----------------------------------------------------------------------


class TestProbe:
    @respx.mock
    def test_carries_no_fresh_after_no_key_no_caller_header_and_captures_nothing(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(
            return_value=httpx.Response(200, json=PROFILE_BODY, headers={"Fresh-After": "v1.probe"})
        )
        with pytest.raises(NetworkError) as raised:
            c.for_account(999).todos.create(
                todolist_id=67890, content="a", request_options=RequestOptions(headers={"X-Request-Tag": "mine"})
            )
        assert create.call_count == 1 and probe.call_count == 1
        sent = probe.calls.last.request.headers
        assert "fresh-after" not in sent
        assert "idempotency-key" not in sent
        assert "x-request-tag" not in sent
        assert c.fresh_after.tokens() == ["v1.live"]
        assert raised.value.idempotency_key == keys(create)[0]
        assert raised.value.retryable is False
        assert c.http._consistency.support == "not_honoured"

    @respx.mock
    def test_its_own_failure_is_discarded_and_it_is_sent_once(self):
        c = client()
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(503))
        with pytest.raises(NetworkError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert raised.value.idempotency_key == keys(create)[0]
        assert probe.call_count == 1 and create.call_count == 1

    @respx.mock
    def test_a_401_on_the_probe_is_not_replayed_after_a_refresh(self):
        # SPEC section 13 "Probe on ambiguity": one GetMyProfile, never a second
        # after a token refresh; its 401 is discarded and the create's failure surfaces.
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config())
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(401))
        with pytest.raises(NetworkError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 1 and provider.refreshes == 0
        assert create.call_count == 1 and raised.value.idempotency_key == keys(create)[0]

    @respx.mock
    def test_a_probe_that_advertises_retries_the_create_under_the_same_key(self):
        # Retried under its declared block from then on: a later 503 too.
        c = client()
        create = respx.post(TODOS).mock(side_effect=[lost(), httpx.Response(503), created()])
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 1
        assert create.call_count == 3 and len(set(keys(create))) == 1

    @pytest.mark.parametrize("status", [500, 502, 504, 429, 503, 400, 409])
    @respx.mock
    def test_none_after_any_status_a_5xx_included(self, status):
        respx.post(TODOS).mock(return_value=httpx.Response(status))
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
        with pytest.raises(BasecampError):
            client().for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0

    @pytest.mark.parametrize("unsent", [httpx.ConnectError("refused"), httpx.ConnectTimeout("connect timed out")])
    @respx.mock
    def test_none_after_a_failure_to_connect(self, unsent):
        create = respx.post(TODOS).mock(side_effect=unsent)
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
        with pytest.raises(NetworkError) as raised:
            client().for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0 and create.call_count == 1
        assert raised.value.idempotency_key == keys(create)[0]

    @respx.mock
    def test_a_timeout_after_sending_is_a_lost_response(self):
        respx.post(TODOS).mock(side_effect=httpx.ReadTimeout("read timed out"))
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
        with pytest.raises(NetworkError):
            client().for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 1

    @respx.mock
    def test_none_when_the_client_retries_nothing(self):
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(NetworkError) as raised:
            client(max_retries=1).for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0 and create.call_count == 1
        assert raised.value.idempotency_key == keys(create)[0] and raised.value.retryable is False

    @respx.mock
    def test_none_when_a_401_replay_spent_the_last_attempt(self):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config(max_retries=1))
        create = respx.post(TODOS).mock(side_effect=[httpx.Response(401), lost()])
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(NetworkError):
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert create.call_count == 2 and probe.call_count == 0

    @respx.mock
    def test_none_when_the_body_sends_once(self):
        create = respx.post(f"{BASE}/999/attachments.json").mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        body = RequestBody.from_stream(lambda: iter([b"x"]), content_type="text/plain")._sent_once()
        with pytest.raises(NetworkError) as raised:
            client().for_account(999).attachments.create(body=body, name="a.txt")
        assert probe.call_count == 0 and create.call_count == 1
        assert raised.value.idempotency_key == keys(create)[0]

    @respx.mock
    def test_a_resendable_body_probes(self):
        create = respx.post(f"{BASE}/999/attachments.json").mock(
            side_effect=[lost(), httpx.Response(200, json={"attachable_sgid": "s"})]
        )
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        body = RequestBody.from_stream(lambda: iter([b"x"]), content_type="text/plain")
        client().for_account(999).attachments.create(body=body, name="a.txt")
        assert probe.call_count == 1 and create.call_count == 2 and len(set(keys(create))) == 1

    def test_none_while_support_is_known(self):
        c = client()
        with respx.mock:
            respx.get(PROJECT).mock(return_value=project())
            c.for_account(999).projects.get(project_id=12345)
        with respx.mock:
            create = respx.post(TODOS).mock(side_effect=lost())
            probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
            with pytest.raises(NetworkError):
                c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0 and create.call_count == 1

    @pytest.mark.parametrize("failure", [ExecutorTimeout(), None])
    def test_none_under_an_app_executor(self, failure):
        ex = Recording(failure if failure is not None else reply({"error": "boom"}, 500))
        c = Client(executor=ex, config=config())
        with pytest.raises(BasecampError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert [r.method for r in ex.requests] == ["POST"]
        assert raised.value.idempotency_key == sent_key(ex.requests[0])
        # A lost answer is not safe to resend blind; a 500 keeps its section 6 classification.
        assert raised.value.retryable is (failure is None)


# -- refusals -------------------------------------------------------------------------


class TestRefusals:
    @pytest.mark.parametrize(
        "status,code",
        [(409, "idempotency_outcome_unknown"), (409, "idempotency_unreplayable"), (410, "idempotency_key_expired")],
    )
    @respx.mock
    def test_the_outcome_unknown_error(self, status, code):
        route = respx.post(TODOS).mock(return_value=refusal(status, code, {**HONOURED, "X-Request-Id": "req-1"}))
        with pytest.raises(OutcomeUnknownError) as raised:
            client().for_account(999).todos.create(todolist_id=67890, content="a")
        e = raised.value
        assert route.call_count == 1
        assert e.idempotency_key == keys(route)[0] and V7.fullmatch(e.idempotency_key or "")
        assert e.http_status == status
        assert e.retryable is False
        assert e.exit_code == ExitCode.API == 7
        assert e.code == ErrorCode.API == "api_error"  # ErrorCode is closed; the class is the identity
        assert e.request_id == "req-1"
        assert isinstance(e, ApiError)  # an `except ApiError` still catches it
        assert basecamp.OutcomeUnknownError is OutcomeUnknownError

    def test_a_plain_409_is_final_and_a_refusal_code_on_a_put_is_no_refusal(self):
        c = client()
        honour(c)
        with respx.mock:
            self._plain_409(c)

    def _plain_409(self, c):
        create = respx.post(TODOS).mock(return_value=httpx.Response(409, json={"error": "conflict"}))
        respx.put(PROJECT).mock(return_value=refusal(409, "idempotency_outcome_unknown"))
        with pytest.raises(ApiError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert not isinstance(raised.value, OutcomeUnknownError)
        assert create.call_count == 1
        with pytest.raises(ApiError) as raised:
            c.for_account(999).projects.update(project_id=12345, name="x")
        assert not isinstance(raised.value, OutcomeUnknownError)
        assert raised.value.idempotency_key is None

    def test_an_honoured_origin_retries_a_409_in_progress_after_its_retry_after(self):
        c = client()
        honour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(
                side_effect=[refusal(409, "idempotency_in_progress", {"Retry-After": "1"}), created()]
            )
            start = time.monotonic()
            c.for_account(999).todos.create(todolist_id=67890, content="a")
            assert time.monotonic() - start >= 1.0
        assert route.call_count == 2 and len(set(keys(route))) == 1

    @respx.mock
    def test_a_refused_minted_key_is_resent_once_without_it_and_never_retried(self):
        route = respx.post(TODOS).mock(
            side_effect=[refusal(400, "idempotency_unsupported", HONOURED), httpx.Response(503), created()]
        )
        with pytest.raises(ApiError) as raised:
            client().for_account(999).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 2
        first, second = keys(route)
        assert V7.fullmatch(first or "") and second is None
        assert raised.value.http_status == 503
        assert raised.value.idempotency_key is None  # the keyless request sent none

    @respx.mock
    def test_a_refused_callers_key_fails_as_any_400(self):
        route = respx.post(TODOS).mock(return_value=refusal(400, "idempotency_unsupported", HONOURED))
        with pytest.raises(ValidationError) as raised:
            client().for_account(999).todos.create(
                todolist_id=67890, content="a", request_options=RequestOptions(headers={"Idempotency-Key": CALLER_KEY})
            )
        assert route.call_count == 1
        assert raised.value.idempotency_key == CALLER_KEY


class TestKeyOnErrors:
    @respx.mock
    def test_every_other_error_keeps_its_type_and_gains_the_key(self):
        route = respx.post(TODOS).mock(return_value=httpx.Response(404))
        with pytest.raises(NotFoundError) as raised:
            client().for_account(999).todos.create(todolist_id=67890, content="a")
        assert raised.value.code == ErrorCode.NOT_FOUND
        assert raised.value.idempotency_key == keys(route)[0]

    def test_retries_exhausted_carry_the_key(self):
        c = client(max_retries=2)
        honour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=httpx.Response(503))
            with pytest.raises(ApiError) as raised:
                c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 2
        assert raised.value.idempotency_key == keys(route)[0]

    @respx.mock
    def test_no_key_on_another_requests_error(self):
        respx.get(PROJECT).mock(return_value=httpx.Response(404))
        with pytest.raises(NotFoundError) as raised:
            client().for_account(999).projects.get(project_id=12345)
        assert raised.value.idempotency_key is None
        assert NetworkError().idempotency_key is None


# -- a configure hook may not touch the key ----------------------------------------


KEY_REFUSED = "may not add, remove or change the Idempotency-Key"


def _without_key(request: httpx.Request) -> None:
    del request.headers["Idempotency-Key"]


def _other_key(request: httpx.Request) -> None:
    request.headers["Idempotency-Key"] = OTHER_KEY


def _add_key(request: httpx.Request) -> None:
    if "idempotency-key" not in request.headers:
        request.headers["Idempotency-Key"] = OTHER_KEY


CHANGES = pytest.mark.parametrize("change", [_without_key, _other_key], ids=["removed", "replaced"])


def _on_later_attempts(change):
    """A hook that keeps the key on attempt 1 and applies ``change`` from attempt 2."""
    attempts: list[int] = []

    def configure(request: httpx.Request) -> None:
        attempts.append(1)
        if len(attempts) > 1:
            change(request)

    return configure


class TestConfigureMayNotTouchTheKey:
    """The Idempotency-Key is the SDK's, not configure's (SPEC section 13): a hook
    that adds, removes or changes it is refused with usage before that request
    is sent, on every attempt, and nothing more is sent."""

    @CHANGES
    def test_a_change_on_the_first_attempt_sends_nothing(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                client().for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=change)
                )
        assert route.call_count == 0
        assert refused.value.idempotency_key is None  # nothing went out

    @CHANGES
    def test_a_change_of_a_callers_key_sends_nothing(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                client().for_account(999).todos.create(
                    todolist_id=67890,
                    content="a",
                    request_options=RequestOptions(headers={"Idempotency-Key": CALLER_KEY}, configure=change),
                )
        assert route.call_count == 0
        assert refused.value.idempotency_key is None  # nothing went out

    def test_a_key_added_to_a_read_sends_nothing(self):
        with respx.mock:
            route = respx.get(PROJECT).mock(return_value=project())
            with pytest.raises(UsageError, match=KEY_REFUSED):
                client().for_account(999).projects.get(
                    project_id=12345, request_options=RequestOptions(configure=_add_key)
                )
        assert route.call_count == 0

    def test_a_key_added_to_the_keyless_resend_is_never_sent(self):
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[refusal(400, "idempotency_unsupported"), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                client().for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=_add_key)
                )
        assert route.call_count == 1
        assert V7.fullmatch(keys(route)[0] or "")
        assert refused.value.idempotency_key == keys(route)[0]  # the keyed attempt went out

    def test_a_hook_that_keeps_the_key_still_retries(self):
        c = client()
        honour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(503), created()])
            c.for_account(999).todos.create(
                todolist_id=67890,
                content="a",
                # Same value, other spelling of the name: the key is unchanged.
                request_options=RequestOptions(
                    configure=lambda r: r.headers.__setitem__("idempotency-key", r.headers["Idempotency-Key"])
                ),
            )
        assert route.call_count == 2 and len(set(keys(route))) == 1

    @CHANGES
    def test_a_change_on_the_retry_ends_the_call_after_one_request(self, change):
        c = client()
        honour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(503), created(), created()])
            probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                c.for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=_on_later_attempts(change))
                )
        assert route.call_count == 1 and probe.call_count == 0
        assert V7.fullmatch(keys(route)[0] or "")
        assert refused.value.idempotency_key == keys(route)[0]  # attempt 1 went out

    @CHANGES
    def test_a_change_on_the_retry_after_a_lost_response_is_neither_probed_nor_sent(self, change):
        # Support unknown: the lost response probes, the probe honours, the
        # retry's hook changes the key, and the call ends there.
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[lost(), created(), created()])
            respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                client().for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=_on_later_attempts(change))
                )
        assert route.call_count == 1
        assert refused.value.idempotency_key == keys(route)[0]  # attempt 1 went out

    @CHANGES
    def test_a_change_on_the_401_replay_is_never_sent(self, change):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config())
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                c.for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=_on_later_attempts(change))
                )
        assert route.call_count == 1
        assert refused.value.idempotency_key == keys(route)[0]  # attempt 1 went out

    @pytest.mark.asyncio
    @CHANGES
    async def test_async_a_change_on_the_first_attempt_sends_nothing(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                await (
                    aclient()
                    .for_account(999)
                    .todos.create(todolist_id=67890, content="a", request_options=RequestOptions(configure=change))
                )
        assert route.call_count == 0
        assert refused.value.idempotency_key is None  # nothing went out

    @pytest.mark.asyncio
    async def test_async_a_key_added_to_a_read_sends_nothing(self):
        with respx.mock:
            route = respx.get(PROJECT).mock(return_value=project())
            with pytest.raises(UsageError, match=KEY_REFUSED):
                await (
                    aclient()
                    .for_account(999)
                    .projects.get(project_id=12345, request_options=RequestOptions(configure=_add_key))
                )
        assert route.call_count == 0

    @pytest.mark.asyncio
    async def test_async_a_key_added_to_the_keyless_resend_is_never_sent(self):
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[refusal(400, "idempotency_unsupported"), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                await (
                    aclient()
                    .for_account(999)
                    .todos.create(todolist_id=67890, content="a", request_options=RequestOptions(configure=_add_key))
                )
        assert route.call_count == 1
        assert refused.value.idempotency_key == keys(route)[0]  # the keyed attempt went out

    @pytest.mark.asyncio
    @CHANGES
    async def test_async_a_change_on_the_retry_ends_the_call_after_one_request(self, change):
        c = aclient()
        await ahonour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(503), created(), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                await c.for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=_on_later_attempts(change))
                )
        assert route.call_count == 1
        assert refused.value.idempotency_key == keys(route)[0]  # attempt 1 went out

    @pytest.mark.asyncio
    @CHANGES
    async def test_async_a_change_on_the_401_replay_is_never_sent(self, change):
        provider = _AsyncRefreshableProvider()
        c = AsyncClient(token_provider=provider, config=config())
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED) as refused:
                await c.for_account(999).todos.create(
                    todolist_id=67890, content="a", request_options=RequestOptions(configure=_on_later_attempts(change))
                )
        assert route.call_count == 1
        assert refused.value.idempotency_key == keys(route)[0]  # attempt 1 went out


def _keyed_post(configure) -> ExecutorRequest:
    """A hand-built keyed create, retry-eligible on a 503, its configure riding in its options."""
    return ExecutorRequest(
        method="POST",
        url=TODOS,
        headers={"Content-Type": "application/json", "Idempotency-Key": CALLER_KEY},
        body=RequestBody.from_bytes(b"{}", content_type="application/json"),
        idempotent=True,
        operation_id="CreateTodo",
        request_options=RequestOptions(configure=configure),
        retry_policy=RetryPolicy(max_attempts=3, retry_on=frozenset({503}), base_delay_ms=1, backoff="constant"),
    )


class TestConfigureMayNotTouchTheKeyOnTheDefaultExecutor:
    """DefaultExecutor.execute sends the key in the request's own headers, not
    one the client minted: the same refusal holds there."""

    @CHANGES
    def test_a_change_on_the_first_attempt_sends_nothing(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            with pytest.raises(UsageError, match=KEY_REFUSED):
                DefaultExecutor(access_token="t", config=config()).execute(_keyed_post(change))
        assert route.call_count == 0

    @CHANGES
    def test_a_change_on_the_retry_ends_the_call_after_one_request(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(503), created(), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED):
                DefaultExecutor(access_token="t", config=config()).execute(_keyed_post(_on_later_attempts(change)))
        assert route.call_count == 1 and keys(route) == [CALLER_KEY]

    @pytest.mark.asyncio
    @CHANGES
    async def test_async_a_change_on_the_first_attempt_sends_nothing(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            with pytest.raises(UsageError, match=KEY_REFUSED):
                await AsyncDefaultExecutor(access_token="t", config=config()).execute(_keyed_post(change))
        assert route.call_count == 0

    @pytest.mark.asyncio
    @CHANGES
    async def test_async_a_change_on_the_retry_ends_the_call_after_one_request(self, change):
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(503), created(), created()])
            with pytest.raises(UsageError, match=KEY_REFUSED):
                await AsyncDefaultExecutor(access_token="t", config=config()).execute(
                    _keyed_post(_on_later_attempts(change))
                )
        assert route.call_count == 1 and keys(route) == [CALLER_KEY]


class TestALostCreateThroughTheDefaultExecutor:
    """An app executor wrapping DefaultExecutor reads its error before the
    client does: a retryable one would have it send the create twice."""

    @staticmethod
    def _request(*, idempotent, method="POST", url=TODOS, operation="CreateTodo"):
        return ExecutorRequest(
            method=method,
            url=url,
            headers={"Accept": "application/json", "Idempotency-Key": CALLER_KEY},
            idempotent=idempotent,
            operation_id=operation,
            retry_policy=RetryPolicy(max_attempts=2, retry_on=frozenset({503}), base_delay_ms=1, backoff="constant"),
        )

    @pytest.mark.parametrize(("idempotent", "sends"), [(False, 1), (True, 2)])
    def test_it_is_not_retryable_and_names_the_key(self, idempotent, sends):
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=httpx.ReadError("reset"))
            with pytest.raises(NetworkError) as raised:
                DefaultExecutor(access_token="t", config=config()).execute(self._request(idempotent=idempotent))
        assert route.call_count == sends
        assert raised.value.retryable is False and raised.value.idempotency_key == CALLER_KEY

    @pytest.mark.asyncio
    @pytest.mark.parametrize(("idempotent", "sends"), [(False, 1), (True, 2)])
    async def test_async_it_is_not_retryable_and_names_the_key(self, idempotent, sends):
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=httpx.ReadError("reset"))
            with pytest.raises(NetworkError) as raised:
                await AsyncDefaultExecutor(access_token="t", config=config()).execute(
                    self._request(idempotent=idempotent)
                )
        assert route.call_count == sends
        assert raised.value.retryable is False and raised.value.idempotency_key == CALLER_KEY

    def test_a_reads_stays_retryable_and_names_none(self):
        with respx.mock:
            respx.get(PROJECT).mock(side_effect=httpx.ReadError("reset"))
            with pytest.raises(NetworkError) as raised:
                DefaultExecutor(access_token="t", config=config()).execute(
                    self._request(idempotent=True, method="GET", url=PROJECT, operation="GetProject")
                )
        assert raised.value.retryable is True and raised.value.idempotency_key is None

    def test_an_auth_failure_before_the_send_names_none(self):
        class Down:
            def authenticate(self, headers):
                raise NetworkError("token endpoint down")

        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            with pytest.raises(NetworkError) as raised:
                DefaultExecutor(auth=Down(), config=config()).execute(self._request(idempotent=False))
        assert route.call_count == 0
        assert raised.value.retryable is True and raised.value.idempotency_key is None


# -- an app executor ------------------------------------------------------------------


class TestAppExecutor:
    def test_idempotent_and_retry_policy_reflect_support_when_the_request_is_built(self):
        ex = Recording(lambda r: reply(TODO_BODY, 201, HONOURED))
        todos = Client(executor=ex, config=config()).for_account(999).todos
        todos.create(todolist_id=67890, content="a")
        todos.create(todolist_id=67890, content="b")
        first, second = ex.requests
        assert V7.fullmatch(sent_key(first) or "")
        assert first.idempotent is False and first.retry_policy.max_attempts == 1
        assert second.idempotent is True
        assert second.retry_policy.max_attempts == 3
        assert second.retry_policy.retry_on == frozenset({429, 503})
        assert sent_key(first) != sent_key(second)

    def test_a_refused_minted_key_hands_the_executor_one_keyless_request(self):
        ex = Recording(reply({"error": "no", "code": "idempotency_unsupported"}, 400, HONOURED), reply(TODO_BODY, 201))
        Client(executor=ex, config=config()).for_account(999).todos.create(todolist_id=67890, content="a")
        first, second = ex.requests
        assert V7.fullmatch(sent_key(first) or "") and sent_key(second) is None
        assert second.idempotent is False and second.retry_policy.max_attempts == 1

    def test_a_refused_callers_key_is_not_resent(self):
        ex = Recording(reply({"error": "no", "code": "idempotency_unsupported"}, 400))
        with pytest.raises(ValidationError) as raised:
            Client(executor=ex, config=config()).for_account(999).todos.create(
                todolist_id=67890, content="a", request_options=RequestOptions(headers={"Idempotency-Key": CALLER_KEY})
            )
        assert len(ex.requests) == 1 and raised.value.idempotency_key == CALLER_KEY

    def test_the_outcome_unknown_error(self):
        ex = Recording(reply({"error": "gone", "code": "idempotency_key_expired"}, 410))
        with pytest.raises(OutcomeUnknownError) as raised:
            Client(executor=ex, config=config()).for_account(999).todos.create(todolist_id=67890, content="a")
        assert raised.value.http_status == 410
        assert raised.value.idempotency_key == sent_key(ex.requests[0])

    def test_the_default_executor_under_a_client_retries_a_409_in_progress_with_one_key(self):
        c = Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())
        with respx.mock:
            route = respx.post(TODOS).mock(
                side_effect=[created(HONOURED), refusal(409, "idempotency_in_progress"), created()]
            )
            todos = c.for_account(999).todos
            todos.create(todolist_id=67890, content="honour")
            todos.create(todolist_id=67890, content="a")
        assert route.call_count == 3
        assert keys(route)[1] == keys(route)[2]

    def test_the_default_executor_does_not_retry_a_409_on_an_idempotent_post(self):
        options = RequestOptions(headers={"Idempotency-Key": '"k"'})
        c = Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())
        with respx.mock:
            route = respx.post(f"{BASE}/999/todos/111/completion.json").mock(
                return_value=refusal(409, "idempotency_in_progress")
            )
            with pytest.raises(BasecampError):
                c.for_account(999).todos.complete(todo_id=111, request_options=options)
        assert route.call_count == 1


# -- async ------------------------------------------------------------------------------


class TestAsync:
    @pytest.mark.asyncio
    async def test_one_key_across_a_401_replay_and_retries_on_an_honoured_origin(self):
        provider = _AsyncRefreshableProvider()
        c = AsyncClient(token_provider=provider, config=config(max_retries=5))
        await ahonour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), lost(), created()])
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert provider.refreshes == 1
        # CreateTodo declares retry.max 3: the 401 replay spends one of them.
        assert route.call_count == 3 and len(set(keys(route))) == 1 and V7.fullmatch(keys(route)[0] or "")

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_probe_that_advertises_retries_the_create_under_the_same_key(self):
        c = aclient()
        c.fresh_after.absorb("v1.live")
        create = respx.post(TODOS).mock(side_effect=[lost(), created()])
        probe = respx.get(PROFILE).mock(
            return_value=httpx.Response(200, json=PROFILE_BODY, headers={**HONOURED, "Fresh-After": "v1.probe"})
        )
        await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 1
        assert "fresh-after" not in probe.calls.last.request.headers
        assert c.fresh_after.tokens() == ["v1.live"]
        assert create.call_count == 2 and len(set(keys(create))) == 1

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_401_on_the_probe_is_not_replayed_after_a_refresh(self):
        provider = _AsyncRefreshableProvider()
        c = AsyncClient(token_provider=provider, config=config())
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(401))
        with pytest.raises(NetworkError) as raised:
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 1 and provider.refreshes == 0
        assert create.call_count == 1 and raised.value.idempotency_key == keys(create)[0]

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_probe_that_does_not_advertise_surfaces_the_creates_error(self):
        c = aclient()
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
        with pytest.raises(NetworkError) as raised:
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 1 and create.call_count == 1
        assert raised.value.retryable is False and raised.value.idempotency_key == keys(create)[0]

    @pytest.mark.asyncio
    @respx.mock
    async def test_no_probe_when_the_client_retries_nothing(self):
        create = respx.post(TODOS).mock(side_effect=lost())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(NetworkError) as raised:
            await aclient(max_retries=1).for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0 and create.call_count == 1
        assert raised.value.retryable is False

    @pytest.mark.asyncio
    async def test_support_is_shared_by_account_clients(self):
        c = aclient()
        await ahonour(c)
        with respx.mock:
            route = respx.post(f"{BASE}/2/todolists/67890/todos.json").mock(
                side_effect=[httpx.Response(503), created()]
            )
            await c.for_account(2).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 2 and len(set(keys(route))) == 1

    @pytest.mark.asyncio
    @respx.mock
    async def test_refusals(self):
        c = aclient()
        route = respx.post(TODOS).mock(
            side_effect=[
                refusal(400, "idempotency_unsupported"),
                created(),
                refusal(409, "idempotency_unreplayable"),
            ]
        )
        await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert keys(route)[1] is None and V7.fullmatch(keys(route)[0] or "")
        with pytest.raises(OutcomeUnknownError) as raised:
            await c.for_account(999).todos.create(todolist_id=67890, content="b")
        assert raised.value.idempotency_key == keys(route)[2]
        assert raised.value.http_status == 409

    @pytest.mark.asyncio
    @respx.mock
    async def test_none_after_a_failure_to_connect_and_the_key_on_the_error(self):
        create = respx.post(TODOS).mock(side_effect=httpx.ConnectError("refused"))
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
        with pytest.raises(NetworkError) as raised:
            await aclient().for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0
        assert raised.value.idempotency_key == keys(create)[0] and raised.value.retryable is False

    @pytest.mark.asyncio
    async def test_an_app_executor_never_probes_and_resends_a_refused_minted_key_keyless(self):
        ex = AsyncRecording(ExecutorTimeout())
        c = AsyncClient(executor=ex, config=config())
        with pytest.raises(NetworkError) as raised:
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert [r.method for r in ex.requests] == ["POST"]
        assert raised.value.idempotency_key == sent_key(ex.requests[0])

        ex = AsyncRecording(
            reply({"error": "no", "code": "idempotency_unsupported"}, 400), reply(TODO_BODY, 201, HONOURED)
        )
        c = AsyncClient(executor=ex, config=config())
        await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert sent_key(ex.requests[1]) is None
        await c.for_account(999).todos.create(todolist_id=67890, content="b")
        assert ex.requests[2].idempotent is True

    @pytest.mark.asyncio
    async def test_the_async_default_executor_under_a_client_retries_a_409_in_progress(self):
        c = AsyncClient(executor=AsyncDefaultExecutor(access_token="t", config=config()), config=config())
        with respx.mock:
            route = respx.post(TODOS).mock(
                side_effect=[created(HONOURED), refusal(409, "idempotency_in_progress"), created()]
            )
            await c.for_account(999).todos.create(todolist_id=67890, content="honour")
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 3 and keys(route)[1] == keys(route)[2]


# -- only a read can be cache-only ---------------------------------------------------

# SPEC section 13: only a GET or HEAD is cache-only. A create carrying a
# caller's only-if-cached reached the origin, so its 2xx tells key support.
CACHE_ONLY_WRITE = pytest.mark.parametrize(
    "cache_only", [CACHE_ONLY, CACHE_ONLY_BY_CONFIGURE], ids=["header", "configure"]
)


class TestAWriteIsNeverCacheOnly:
    @CACHE_ONLY_WRITE
    def test_a_creates_2xx_with_only_if_cached_withdraws_support(self, cache_only):
        c = client()
        honour(c)
        with respx.mock:
            route = respx.post(TODOS).mock(return_value=created())
            c.for_account(999).todos.create(todolist_id=67890, content="a", request_options=cache_only)
        assert "only-if-cached" in route.calls.last.request.headers["cache-control"]
        assert c.http._consistency.support == "not_honoured"

    @CACHE_ONLY_WRITE
    @pytest.mark.asyncio
    async def test_async_a_creates_2xx_with_only_if_cached_withdraws_support(self, cache_only):
        c = aclient()
        await ahonour(c)
        with respx.mock:
            respx.post(TODOS).mock(return_value=created())
            await c.for_account(999).todos.create(todolist_id=67890, content="a", request_options=cache_only)
        assert c.http._consistency.support == "not_honoured"

    def test_through_an_app_executor_a_creates_2xx_with_only_if_cached_withdraws_support(self):
        c = Client(executor=Recording(reply(TODO_BODY, 201)), config=config())
        c.http._consistency.observe(200, HONOURED)
        c.for_account(999).todos.create(todolist_id=67890, content="a", request_options=CACHE_ONLY)
        assert c.http._consistency.support == "not_honoured"

    @pytest.mark.asyncio
    async def test_async_through_an_app_executor_a_creates_honoured_header_with_only_if_cached_counts(self):
        c = AsyncClient(executor=AsyncRecording(reply(TODO_BODY, 201, HONOURED)), config=config())
        await c.for_account(999).todos.create(todolist_id=67890, content="a", request_options=CACHE_ONLY)
        assert c.http._consistency.support == "honoured"


# -- a token refresh that fails is not a lost response --------------------------------

# SPEC section 13 "Probe on ambiguity": only the create's own lost response
# probes. A NetworkError from the token provider's refresh, after the create's
# 401, says nothing about the create: no GetMyProfile goes out, and the
# refresh's own error surfaces.
REFRESH_DOWN = NetworkError("token endpoint unreachable")


class _FailingRefreshProvider(StaticTokenProvider):
    refreshable = True

    def refresh(self) -> bool:
        raise REFRESH_DOWN


class _AsyncFailingRefreshProvider:
    refreshable = True

    async def access_token(self) -> str:
        return "t"

    async def refresh(self) -> bool:
        raise REFRESH_DOWN


class TestARefreshFailureDoesNotProbe:
    @respx.mock
    def test_a_refresh_network_error_after_a_creates_401_sends_no_probe(self):
        c = Client(token_provider=_FailingRefreshProvider("t"), config=config())
        create = respx.post(TODOS).mock(return_value=httpx.Response(401))
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(BasecampError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0
        assert create.call_count == 1
        assert raised.value is REFRESH_DOWN

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_a_refresh_network_error_after_a_creates_401_sends_no_probe(self):
        c = AsyncClient(token_provider=_AsyncFailingRefreshProvider(), config=config())
        create = respx.post(TODOS).mock(return_value=httpx.Response(401))
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(BasecampError) as raised:
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert probe.call_count == 0
        assert create.call_count == 1
        assert raised.value is REFRESH_DOWN

    @respx.mock
    def test_control_a_replays_own_lost_response_still_probes(self):
        # The gate is the refresh's failure, not the 401 before it: the
        # replay a refresh made is the create's own request, and its lost
        # response probes as any other does.
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config())
        create = respx.post(TODOS).mock(side_effect=[httpx.Response(401), lost()])
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY))
        with pytest.raises(NetworkError):
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert provider.refreshes == 1 and create.call_count == 2 and probe.call_count == 1


# -- a 201 whose body cannot be decoded ---------------------------------------------------

# SPEC section 13 "The key on an ambiguous failure": a keyed create answered
# 201 whose body fails to decode surfaces the decoder's own error, which
# carries the key the request sent. It is no lost response: nothing probes and
# nothing is resent. The keyless resend's own reply, a PUT and an idempotent
# POST carry none.
UNDECODABLE = b'{"id": 111'
BOOKMARK = f"{BASE}/999/recordings/5/bookmark.json"


def undecodable(status=201) -> httpx.Response:
    return httpx.Response(status, content=UNDECODABLE, headers={"Content-Type": "application/json"})


def undecodable_reply(status=201) -> ExecutorResponse:
    return ExecutorResponse(status=status, headers={"Content-Type": "application/json"}, body=UNDECODABLE)


def carried(error: BaseException) -> str | None:
    return getattr(error, "idempotency_key", None)


class TestAnUndecodableCreatedBody:
    @respx.mock
    def test_carries_the_key_it_sent(self):
        c = client()
        create = respx.post(TODOS).mock(return_value=undecodable())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(ValueError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert carried(raised.value) == keys(create)[0]
        assert V7.fullmatch(carried(raised.value) or "")
        assert create.call_count == 1 and probe.call_count == 0

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_carries_the_key_it_sent(self):
        c = aclient()
        create = respx.post(TODOS).mock(return_value=undecodable())
        probe = respx.get(PROFILE).mock(return_value=httpx.Response(200, json=PROFILE_BODY, headers=HONOURED))
        with pytest.raises(ValueError) as raised:
            await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert carried(raised.value) == keys(create)[0]
        assert create.call_count == 1 and probe.call_count == 0

    def test_through_an_app_executor_carries_the_key_it_sent(self):
        ex = Recording(undecodable_reply())
        with pytest.raises(ValueError) as raised:
            Client(executor=ex, config=config()).for_account(999).todos.create(todolist_id=67890, content="a")
        assert len(ex.requests) == 1
        assert carried(raised.value) == sent_key(ex.requests[0])

    @pytest.mark.asyncio
    async def test_async_through_an_app_executor_carries_the_key_it_sent(self):
        ex = AsyncRecording(undecodable_reply())
        with pytest.raises(ValueError) as raised:
            await (
                AsyncClient(executor=ex, config=config()).for_account(999).todos.create(todolist_id=67890, content="a")
            )
        assert len(ex.requests) == 1
        assert carried(raised.value) == sent_key(ex.requests[0])

    def test_through_the_default_executor_carries_the_key_it_sent(self):
        c = Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())
        with respx.mock:
            create = respx.post(TODOS).mock(return_value=undecodable())
            with pytest.raises(ValueError) as raised:
                c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert carried(raised.value) == keys(create)[0]

    @respx.mock
    def test_the_keyless_resends_own_reply_carries_none(self):
        c = client()
        create = respx.post(TODOS).mock(side_effect=[refusal(400, "idempotency_unsupported"), undecodable()])
        with pytest.raises(ValueError) as raised:
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert keys(create)[1] is None
        assert carried(raised.value) is None

    def test_through_an_app_executor_the_keyless_resends_own_reply_carries_none(self):
        ex = Recording(reply({"error": "no", "code": "idempotency_unsupported"}, 400), undecodable_reply())
        with pytest.raises(ValueError) as raised:
            Client(executor=ex, config=config()).for_account(999).todos.create(todolist_id=67890, content="a")
        assert sent_key(ex.requests[1]) is None
        assert carried(raised.value) is None

    @respx.mock
    def test_a_put_carries_none(self):
        respx.put(PROJECT).mock(return_value=undecodable(200))
        with pytest.raises(ValueError) as raised:
            client().for_account(999).projects.update(project_id=12345, name="x")
        assert carried(raised.value) is None

    @respx.mock
    def test_an_idempotent_post_with_a_callers_key_header_carries_none(self):
        route = respx.post(BOOKMARK).mock(return_value=undecodable(200))
        with pytest.raises(ValueError) as raised:
            client().for_account(999).bookmarks.create_bookmark(
                recording_id=5, request_options=RequestOptions(headers={"Idempotency-Key": CALLER_KEY})
            )
        assert route.calls.last.request.headers["idempotency-key"] == CALLER_KEY
        assert carried(raised.value) is None
