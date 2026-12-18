"""Read-your-writes tokens and idempotency keys (SPEC section 13): what the fixtures can't reach.

The conformance fixtures (read_your_writes.json, idempotency_key.json) run one
call at a time on the default stack; these cover concurrency, the clock, the
caps, the jar's handle, the executor stack, the 401 replay and account clients.
"""

from __future__ import annotations

import asyncio
import json
import re
import threading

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
    NotConfirmedError,
    RequestOptions,
)
from basecamp._consistency import FRESH_AFTER_MAX_HEADER_BYTES, FreshAfterJar
from basecamp.auth import StaticTokenProvider
from basecamp.errors import ApiError, BasecampError, UsageError

BASE = "https://3.basecampapi.com"
PROJECT = f"{BASE}/999/projects/12345.json"
PROJECTS = f"{BASE}/999/projects.json"
TODOS = f"{BASE}/999/todolists/67890/todos.json"
PROJECT_BODY = {
    "id": 12345,
    "status": "active",
    "created_at": "2025-01-01T00:00:00Z",
    "updated_at": "2025-01-01T00:00:00Z",
    "name": "P",
    "url": f"{BASE}/999/projects/12345.json",
    "app_url": "https://3.basecamp.com/999/projects/12345",
}
TODO_BODY = {"id": 111, "content": "New todo"}
MINTED = re.compile(r'"[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"')


def config() -> Config:
    return Config(base_url=BASE, base_delay=0.001, max_jitter=0.0)


def client() -> Client:
    return Client(access_token="t", config=config())


def ok(body=None, status=200, headers=None) -> httpx.Response:
    return httpx.Response(status, json=body if body is not None else PROJECT_BODY, headers=headers or {})


class Clock:
    def __init__(self) -> None:
        self.now = 1000.0

    def __call__(self) -> float:
        return self.now


# -- the jar ------------------------------------------------------------------


class TestJar:
    def test_absorb_tokens_clear(self):
        jar = FreshAfterJar()
        assert jar.tokens() == []
        jar.absorb("v1.a")
        jar.absorb("v1.b")
        assert jar.tokens() == ["v1.a", "v1.b"]
        jar.absorb("v1.a")  # the same token again moves to the newest slot
        assert jar.tokens() == ["v1.b", "v1.a"]
        jar.clear()
        assert jar.tokens() == []

    @pytest.mark.parametrize("bad", ["", "a b", "a,b", "v1.a, v1.b", "x" * 513, "tök", None, 5])
    def test_absorb_refuses_a_value_outside_the_grammar(self, bad):
        jar = FreshAfterJar()
        with pytest.raises(UsageError):
            jar.absorb(bad)  # type: ignore[arg-type]
        assert jar.tokens() == []

    def test_absorb_takes_the_longest_token(self):
        jar = FreshAfterJar()
        jar.absorb("x" * 512)
        assert jar.tokens() == ["x" * 512]

    def test_holds_at_most_four_dropping_the_oldest(self):
        jar = FreshAfterJar()
        for t in "abcde":
            jar.absorb(f"v1.{t}")
        assert jar.tokens() == ["v1.b", "v1.c", "v1.d", "v1.e"]

    def test_absorb_supersedes_nothing(self):
        jar = FreshAfterJar()
        mark = jar.mark()
        jar.capture(httpx.Headers({"Fresh-After": "v1.write"}), mark)
        jar.absorb("v1.elsewhere")
        assert jar.tokens() == ["v1.write", "v1.elsewhere"]

    def test_an_entry_expires_fifteen_seconds_after_it_arrived(self):
        clock = Clock()
        jar = FreshAfterJar(clock=clock)
        jar.absorb("v1.a")
        clock.now += 14.9
        assert jar.tokens() == ["v1.a"]
        clock.now += 0.1
        assert jar.tokens() == []

    def test_overlapping_requests_answered_in_reverse_order_keep_both(self):
        jar = FreshAfterJar()
        first, second = jar.mark(), jar.mark()  # both built before either answered
        jar.capture(httpx.Headers({"Fresh-After": "v1.second"}), second)
        jar.capture(httpx.Headers({"Fresh-After": "v1.first"}), first)
        assert jar.tokens() == ["v1.second", "v1.first"]

    def test_a_later_request_supersedes_an_earlier_token(self):
        jar = FreshAfterJar()
        jar.capture(httpx.Headers({"Fresh-After": "v1.a"}), jar.mark())
        jar.capture(httpx.Headers({"Fresh-After": "v1.b"}), jar.mark())
        assert jar.tokens() == ["v1.b"]

    def test_the_header_leaves_off_the_oldest_until_it_fits_2048_bytes(self):
        jar = FreshAfterJar()
        tokens = [c * 512 for c in "abcd"]
        for t in tokens:
            jar.absorb(t)
        out = jar.outgoing()
        assert out.value == ", ".join(tokens[1:])
        assert len(out.value.encode()) <= FRESH_AFTER_MAX_HEADER_BYTES
        # Left off the header, not dropped from the jar.
        assert jar.tokens() == tokens

    def test_concurrent_use_from_threads(self):
        jar = FreshAfterJar()

        def work(n: int) -> None:
            for i in range(200):
                jar.absorb(f"v1.{n}-{i}")
                jar.capture(httpx.Headers({"Fresh-After": f"v1.c{n}-{i}"}), jar.mark())
                jar.outgoing()
                jar.tokens()

        threads = [threading.Thread(target=work, args=(n,)) for n in range(8)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        assert 1 <= len(jar.tokens()) <= 4

    def test_repr_shows_no_token(self):
        jar = FreshAfterJar()
        jar.absorb("v1.secretish")
        assert "secretish" not in repr(jar)


# -- through the client ---------------------------------------------------------


class TestClientTokens:
    def test_the_handle_is_shared_by_account_clients(self):
        c = client()
        assert c.fresh_after is c.for_account(1).fresh_after is c.for_account(2).fresh_after
        assert isinstance(c.fresh_after, basecamp.FreshAfterJar)

    @respx.mock
    def test_expiry_with_an_injected_clock(self):
        c = client()
        clock = Clock()
        c.fresh_after._clock = clock
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects
        projects.update(project_id=12345, name="x")
        clock.now += 14.9
        projects.get(project_id=12345)
        clock.now += 0.1
        projects.get(project_id=12345)
        first, second = (call.request.headers for call in reads.calls)
        assert first.get_list("fresh-after") == ["v1.tok"]
        assert first.get("cache-control") == "no-cache"
        assert "fresh-after" not in second
        assert "cache-control" not in second

    @respx.mock
    def test_two_overlapping_writes_answered_in_reverse_order_keep_both(self):
        c = client()
        both_sent = threading.Barrier(2, timeout=5)
        second_done = threading.Event()

        def answer(request: httpx.Request) -> httpx.Response:
            name = json.loads(request.content)["name"]
            both_sent.wait()  # each was built before either was answered
            if name == "first":
                assert second_done.wait(5)
            return ok(headers={"Fresh-After": f"v1.{name}"})

        respx.put(PROJECT).mock(side_effect=answer)
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects

        def write(name: str) -> None:
            projects.update(project_id=12345, name=name)
            if name == "second":
                second_done.set()

        threads = [threading.Thread(target=write, args=(n,)) for n in ("first", "second")]
        for t in threads:
            t.start()
        for t in threads:
            t.join(10)
        assert c.fresh_after.tokens() == ["v1.second", "v1.first"]
        projects.get(project_id=12345)
        assert reads.calls.last.request.headers["fresh-after"] == "v1.second, v1.first"

    @respx.mock
    def test_the_read_header_is_capped_at_2048_bytes(self):
        c = client()
        tokens = [ch * 512 for ch in "abcd"]
        for t in tokens:
            c.fresh_after.absorb(t)
        reads = respx.get(PROJECT).mock(return_value=ok())
        c.for_account(999).projects.get(project_id=12345)
        sent = reads.calls.last.request.headers["fresh-after"]
        assert sent == ", ".join(tokens[1:])

    @respx.mock
    def test_a_cache_only_read_neither_carries_nor_captures(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        reads = respx.get(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.from-a-store"}))
        c.for_account(999).projects.get(
            project_id=12345, request_options=RequestOptions(headers={"Cache-Control": "only-if-cached"})
        )
        sent = reads.calls.last.request.headers
        assert "fresh-after" not in sent
        assert sent.get_list("cache-control") == ["only-if-cached"]
        assert c.fresh_after.tokens() == ["v1.live"]

    @respx.mock
    def test_a_callers_headers_replace_the_sdks(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        reads = respx.get(PROJECT).mock(return_value=ok())
        c.for_account(999).projects.get(
            project_id=12345,
            request_options=RequestOptions(headers={"fresh-after": "v1.mine", "cache-control": "max-age=0"}),
        )
        sent = reads.calls.last.request.headers
        assert sent.get_list("fresh-after") == ["v1.mine"]
        assert sent.get_list("cache-control") == ["max-age=0"]

    @respx.mock
    def test_no_token_goes_off_the_api_origin(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        local = respx.get("http://localhost:9999/x").mock(return_value=ok(headers={"Fresh-After": "v1.local"}))
        c.http.get("http://localhost:9999/x")
        assert "fresh-after" not in local.calls.last.request.headers
        assert c.fresh_after.tokens() == ["v1.live"]

    @respx.mock
    def test_an_unknown_mode_is_automatic(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        reads = respx.get(PROJECT).mock(return_value=ok())
        c.for_account(999).projects.get(project_id=12345, request_options=RequestOptions(freshness="sometimes"))
        assert reads.calls.last.request.headers["fresh-after"] == "v1.live"

    @respx.mock
    def test_an_error_response_captures(self):
        c = client()
        respx.put(PROJECT).mock(return_value=httpx.Response(422, json={"error": "no"}, headers={"Fresh-After": "v1.e"}))
        with pytest.raises(BasecampError):
            c.for_account(999).projects.update(project_id=12345, name="x")
        assert c.fresh_after.tokens() == ["v1.e"]


class TestRequire:
    @respx.mock
    def test_a_walk_fails_on_the_first_page_not_confirmed_fresh(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        pages = respx.get(url__regex=rf"{re.escape(PROJECTS)}.*").mock(
            side_effect=[
                ok([PROJECT_BODY], headers={"Freshness": "fresh", "Link": f'<{PROJECTS}?page=2>; rel="next"'}),
                ok([PROJECT_BODY], headers={"Freshness": "stale", "Link": f'<{PROJECTS}?page=3>; rel="next"'}),
                ok([PROJECT_BODY], headers={"Freshness": "fresh"}),
            ]
        )
        with pytest.raises(NotConfirmedError) as raised:
            c.for_account(999).projects.list(request_options=RequestOptions(freshness="require"))
        assert raised.value.freshness == "stale"
        assert raised.value.http_status == 200
        assert pages.call_count == 2
        assert all(call.request.headers["fresh-after"] == "v1.live" for call in pages.calls)

    @respx.mock
    def test_a_first_page_unconfirmed_ends_the_walk_at_once(self):
        c = client()
        pages = respx.get(url__regex=rf"{re.escape(PROJECTS)}.*").mock(
            return_value=ok([PROJECT_BODY], headers={"Link": f'<{PROJECTS}?page=2>; rel="next"'})
        )
        with pytest.raises(NotConfirmedError) as raised:
            c.for_account(999).projects.list(request_options=RequestOptions(freshness="require"))
        assert raised.value.freshness == "unknown"
        assert pages.call_count == 1

    @respx.mock
    def test_a_cache_only_read_under_require_always_fails(self):
        c = client()
        respx.get(PROJECT).mock(return_value=ok(headers={"Freshness": "fresh"}))
        with pytest.raises(NotConfirmedError) as raised:
            c.for_account(999).projects.get(
                project_id=12345,
                request_options=RequestOptions(freshness="require", headers={"Cache-Control": "only-if-cached"}),
            )
        assert raised.value.freshness == "unknown"

    @respx.mock
    def test_require_is_ignored_on_a_write(self):
        c = client()
        respx.put(PROJECT).mock(return_value=ok())
        c.http.put(
            "/999/projects/12345.json", json_body={"name": "x"}, request_options=RequestOptions(freshness="require")
        )

    def test_the_error(self):
        e = NotConfirmedError(freshness="invalid", http_status=200)
        assert isinstance(e, BasecampError)
        # Identity is the class; the code stays inside the closed ErrorCode.
        assert e.code == basecamp.ErrorCode.API
        assert e.exit_code == basecamp.ExitCode.API
        assert e.retryable is False
        assert (e.freshness, e.http_status) == ("invalid", 200)
        assert basecamp.NotConfirmedError is NotConfirmedError


# -- idempotency keys -----------------------------------------------------------


class _RefreshableProvider(StaticTokenProvider):
    refreshable = True

    def __init__(self) -> None:
        super().__init__("t")
        self.refreshes = 0

    def refresh(self) -> bool:
        self.refreshes += 1
        return True


def honored(status=201, body=None) -> httpx.Response:
    return httpx.Response(status, json=body or TODO_BODY, headers={"Idempotency-Key-Honored": "?1"})


class TestIdempotencyKeys:
    @respx.mock
    def test_a_minted_key_is_a_quoted_lowercase_uuid4_new_per_call(self):
        c = client()
        route = respx.post(TODOS).mock(return_value=httpx.Response(201, json=TODO_BODY))
        todos = c.for_account(999).todos
        todos.create(todolist_id=67890, content="a")
        todos.create(todolist_id=67890, content="b")
        keys = [call.request.headers["idempotency-key"] for call in route.calls]
        assert all(MINTED.fullmatch(k) for k in keys), keys
        assert keys[0] != keys[1]

    @respx.mock
    def test_the_key_is_minted_once_across_a_401_replay(self):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config())
        route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), httpx.Response(201, json=TODO_BODY)])
        c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert provider.refreshes == 1
        keys = [call.request.headers["idempotency-key"] for call in route.calls]
        assert len(keys) == 2 and keys[0] == keys[1]

    @respx.mock
    def test_the_key_is_minted_once_across_a_401_replay_in_the_retry_loop(self):
        provider = _RefreshableProvider()
        c = Client(token_provider=provider, config=config())
        route = respx.post(TODOS).mock(
            side_effect=[honored(), httpx.Response(401), httpx.Response(503), httpx.Response(201, json=TODO_BODY)]
        )
        todos = c.for_account(999).todos
        todos.create(todolist_id=67890, content="confirm")
        todos.create(todolist_id=67890, content="a")
        keys = [call.request.headers["idempotency-key"] for call in route.calls[1:]]
        assert len(keys) == 3 and len(set(keys)) == 1

    @respx.mock
    def test_confirmation_is_shared_by_account_clients_and_not_by_another_client(self):
        c = client()
        route = respx.post(url__regex=r".*/todolists/67890/todos\.json").mock(
            side_effect=[honored(), httpx.Response(503), httpx.Response(201, json=TODO_BODY), httpx.Response(503)]
        )
        c.for_account(1).todos.create(todolist_id=67890, content="confirm")
        c.for_account(2).todos.create(todolist_id=67890, content="retried")
        assert route.call_count == 3
        with pytest.raises(ApiError):
            client().for_account(2).todos.create(todolist_id=67890, content="not confirmed here")
        assert route.call_count == 4

    @respx.mock
    def test_a_confirmation_mid_call_does_not_turn_that_calls_retries_on(self):
        c = client()
        route = respx.post(TODOS).mock(
            side_effect=[httpx.Response(503, headers={"Idempotency-Key-Honored": "?1"}), honored()]
        )
        with pytest.raises(ApiError):
            c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert route.call_count == 1

    @respx.mock
    def test_a_callers_key_on_a_put_is_sent_as_given_and_confirms_nothing(self):
        c = client()
        route = respx.put(PROJECT).mock(return_value=ok(headers={"Idempotency-Key-Honored": "?1"}))
        c.for_account(999).projects.update(
            project_id=12345, name="x", request_options=RequestOptions(headers={"Idempotency-Key": '"k"'})
        )
        assert route.calls.last.request.headers["idempotency-key"] == '"k"'
        assert not c.http._consistency.confirmed("UpdateProject")

    @pytest.mark.parametrize("bad", ["", "x" * 258, '"' + "x" * 256 + '"', "k\u00e9y", "k\x7fy", "k\x01y"])
    def test_a_callers_key_no_header_can_carry_is_refused(self, bad):
        with pytest.raises(UsageError) as raised:
            RequestOptions(headers={"Idempotency-Key": bad})
        assert bad == "" or bad not in str(raised.value)  # the key is not echoed

    @pytest.mark.parametrize(
        "good", ["8c1f2a4e-1b2c-4d5e-8f90-123456789abc", '"k"', "x" * 257, '"' + "x" * 255 + '"', '"a\\b"', "a b ~"]
    )
    def test_a_callers_key_is_taken_bare_or_quoted(self, good):
        assert RequestOptions(headers={"idempotency-key": good}).headers["idempotency-key"] == good

    @respx.mock
    def test_a_callers_bare_key_is_sent_as_given_on_every_attempt_and_confirms_by_echo(self):
        c = client()
        bare = "8c1f2a4e-1b2c-4d5e-8f90-123456789abc"
        route = respx.post(TODOS).mock(
            side_effect=[
                httpx.Response(201, json=TODO_BODY, headers={"Idempotency-Key": bare}),
                httpx.Response(503),
                httpx.Response(201, json=TODO_BODY),
            ]
        )
        todos = c.for_account(999).todos
        options = RequestOptions(headers={"Idempotency-Key": bare})
        todos.create(todolist_id=67890, content="a", request_options=options)
        todos.create(todolist_id=67890, content="b", request_options=options)
        assert [call.request.headers.get_list("idempotency-key") for call in route.calls] == [[bare]] * 3

    @respx.mock
    def test_the_default_executor_under_a_client_retries_a_confirming_409(self):
        c = Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())
        route = respx.post(TODOS).mock(
            side_effect=[
                honored(),
                httpx.Response(409, json={"error": "in progress"}, headers={"Idempotency-Key-Honored": "?1"}),
                httpx.Response(201, json=TODO_BODY),
            ]
        )
        todos = c.for_account(999).todos
        todos.create(todolist_id=67890, content="confirm")
        todos.create(todolist_id=67890, content="a")
        assert route.call_count == 3
        assert route.calls[1].request.headers["idempotency-key"] == route.calls[2].request.headers["idempotency-key"]

    @respx.mock
    def test_the_default_executor_under_a_client_sends_one_fresh_after(self):
        c = Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects
        projects.update(project_id=12345, name="x")
        projects.get(project_id=12345)
        assert reads.calls.last.request.headers.get_list("fresh-after") == ["v1.tok"]
        assert reads.calls.last.request.headers.get_list("cache-control") == ["no-cache"]


# -- an app executor --------------------------------------------------------------


class Recording:
    def __init__(self, answer) -> None:
        self.answer = answer
        self.requests: list[ExecutorRequest] = []

    def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        self.requests.append(request)
        return self.answer(request)


def reply(body, status=200, headers=None) -> ExecutorResponse:
    return ExecutorResponse(
        status=status, headers={"Content-Type": "application/json", **(headers or {})}, body=json.dumps(body).encode()
    )


def _headers(request: ExecutorRequest) -> dict[str, list[str]]:
    out: dict[str, list[str]] = {}
    for k, v in request.headers.items():
        out.setdefault(k.lower(), []).append(v)
    return out


class TestAppExecutor:
    def test_tokens_go_out_in_the_request_headers_and_come_back_in_the_response(self):
        def answer(request):
            return reply(PROJECT_BODY, headers={"Fresh-After": "v1.x"} if request.method == "PUT" else None)

        ex = Recording(answer)
        projects = Client(executor=ex, config=config()).for_account(999).projects
        projects.update(project_id=12345, name="x")
        projects.get(project_id=12345)
        put, get = (_headers(r) for r in ex.requests)
        assert "fresh-after" not in put
        assert get["fresh-after"] == ["v1.x"]
        assert get["cache-control"] == ["no-cache"]

    def test_a_callers_header_replaces_the_sdks_case_insensitively(self):
        ex = Recording(lambda r: reply(PROJECT_BODY))
        c = Client(executor=ex, config=config())
        c.fresh_after.absorb("v1.live")
        c.for_account(999).projects.get(
            project_id=12345, request_options=RequestOptions(headers={"fresh-after": "v1.mine"})
        )
        assert _headers(ex.requests[-1])["fresh-after"] == ["v1.mine"]

    def test_a_confirmed_create_is_idempotent_with_its_retry_block(self):
        ex = Recording(lambda r: reply(TODO_BODY, 201, {"Idempotency-Key-Honored": "?1"}))
        todos = Client(executor=ex, config=config()).for_account(999).todos
        todos.create(todolist_id=67890, content="a")
        todos.create(todolist_id=67890, content="b")
        first, second = ex.requests
        assert MINTED.fullmatch(_headers(first)["idempotency-key"][0])
        assert first.idempotent is False and first.retry_policy.max_attempts == 1
        assert second.idempotent is True
        assert second.retry_policy.max_attempts == 3
        assert second.retry_policy.retry_on == frozenset({429, 503})
        assert _headers(first)["idempotency-key"] != _headers(second)["idempotency-key"]

    def test_an_echo_confirms_only_when_exact(self):
        def echo(request, exact):
            key = _headers(request)["idempotency-key"][0]
            return reply(TODO_BODY, 201, {"Idempotency-Key": key if exact else key.strip('"')})

        for exact in (False, True):
            ex = Recording(lambda r, exact=exact: echo(r, exact))
            todos = Client(executor=ex, config=config()).for_account(999).todos
            todos.create(todolist_id=67890, content="a")
            todos.create(todolist_id=67890, content="b")
            assert ex.requests[1].idempotent is exact

    def test_require_under_an_executor(self):
        ex = Recording(lambda r: reply(PROJECT_BODY, headers={"Freshness": "stale"}))
        with pytest.raises(NotConfirmedError) as raised:
            Client(executor=ex, config=config()).for_account(999).projects.get(
                project_id=12345, request_options=RequestOptions(freshness="require")
            )
        assert raised.value.freshness == "stale"
        assert ex.requests[0].request_options.freshness == "require"

    def test_invalid_drops_what_the_request_carried(self):
        def answer(request):
            if request.method == "PUT":
                return reply(PROJECT_BODY, headers={"Fresh-After": "v1.x"})
            return reply(PROJECT_BODY, headers={"Freshness": "invalid"})

        c = Client(executor=Recording(answer), config=config())
        projects = c.for_account(999).projects
        projects.update(project_id=12345, name="x")
        projects.get(project_id=12345)
        assert c.fresh_after.tokens() == []


# -- async ------------------------------------------------------------------------


class TestAsync:
    @pytest.mark.asyncio
    @respx.mock
    async def test_two_overlapping_writes_answered_in_reverse_order_keep_both(self):
        c = AsyncClient(access_token="t", config=config())
        second_done = asyncio.Event()
        started: list[str] = []
        both = asyncio.Event()

        async def answer(request: httpx.Request) -> httpx.Response:
            name = json.loads(request.content)["name"]
            started.append(name)
            if len(started) == 2:
                both.set()
            await both.wait()
            if name == "first":
                await second_done.wait()
            return ok(headers={"Fresh-After": f"v1.{name}"})

        respx.put(PROJECT).mock(side_effect=answer)
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects

        async def write(name: str) -> None:
            await projects.update(project_id=12345, name=name)
            if name == "second":
                second_done.set()

        await asyncio.wait_for(asyncio.gather(write("first"), write("second")), 10)
        assert c.fresh_after.tokens() == ["v1.second", "v1.first"]
        await projects.get(project_id=12345)
        assert reads.calls.last.request.headers["fresh-after"] == "v1.second, v1.first"

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_confirmed_create_retries_with_one_key(self):
        c = AsyncClient(access_token="t", config=config())
        route = respx.post(TODOS).mock(
            side_effect=[honored(), httpx.Response(503), httpx.Response(201, json=TODO_BODY)]
        )
        todos = c.for_account(999).todos
        await todos.create(todolist_id=67890, content="confirm")
        await todos.create(todolist_id=67890, content="a")
        assert route.call_count == 3
        assert route.calls[1].request.headers["idempotency-key"] == route.calls[2].request.headers["idempotency-key"]

    @pytest.mark.asyncio
    @respx.mock
    async def test_require_and_capture(self):
        c = AsyncClient(access_token="t", config=config())
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok(headers={"Freshness": "stale"}))
        projects = c.for_account(999).projects
        await projects.update(project_id=12345, name="x")
        with pytest.raises(NotConfirmedError):
            await projects.get(project_id=12345, request_options=RequestOptions(freshness="require"))
        assert reads.calls.last.request.headers["fresh-after"] == "v1.tok"
        assert c.fresh_after is c.for_account(1).fresh_after

    @pytest.mark.asyncio
    @respx.mock
    async def test_the_async_default_executor_under_a_client_sends_one_fresh_after(self):
        c = AsyncClient(executor=AsyncDefaultExecutor(access_token="t", config=config()), config=config())
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects
        await projects.update(project_id=12345, name="x")
        await projects.get(project_id=12345)
        assert reads.calls.last.request.headers.get_list("fresh-after") == ["v1.tok"]


class _AsyncRefreshableProvider:
    refreshable = True

    def __init__(self) -> None:
        self.refreshes = 0

    async def access_token(self) -> str:
        return "t"

    async def refresh(self) -> bool:
        self.refreshes += 1
        return True


class AsyncRecording(Recording):
    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:  # type: ignore[override]
        self.requests.append(request)
        return self.answer(request)


COMPLETION = f"{BASE}/999/todos/111/completion.json"


class TestAsyncTwins:
    """The async stack is a hand copy of the sync one: each behaviour it must keep, run through it."""

    @pytest.mark.asyncio
    @respx.mock
    async def test_the_key_is_minted_once_across_a_401_replay(self):
        provider = _AsyncRefreshableProvider()
        c = AsyncClient(token_provider=provider, config=config())
        route = respx.post(TODOS).mock(side_effect=[httpx.Response(401), httpx.Response(201, json=TODO_BODY)])
        await c.for_account(999).todos.create(todolist_id=67890, content="a")
        assert provider.refreshes == 1
        keys = [call.request.headers["idempotency-key"] for call in route.calls]
        assert len(keys) == 2 and keys[0] == keys[1] and MINTED.fullmatch(keys[0])

    @pytest.mark.asyncio
    @respx.mock
    async def test_the_key_is_minted_once_across_a_401_replay_in_the_retry_loop(self):
        provider = _AsyncRefreshableProvider()
        c = AsyncClient(token_provider=provider, config=config())
        route = respx.post(TODOS).mock(
            side_effect=[honored(), httpx.Response(401), httpx.Response(503), httpx.Response(201, json=TODO_BODY)]
        )
        todos = c.for_account(999).todos
        await todos.create(todolist_id=67890, content="confirm")
        await todos.create(todolist_id=67890, content="a")
        keys = [call.request.headers["idempotency-key"] for call in route.calls[1:]]
        assert len(keys) == 3 and len(set(keys)) == 1

    @pytest.mark.asyncio
    @respx.mock
    async def test_require_on_a_walk_fails_on_the_first_page_not_confirmed_fresh(self):
        c = AsyncClient(access_token="t", config=config())
        c.fresh_after.absorb("v1.live")
        pages = respx.get(url__regex=rf"{re.escape(PROJECTS)}.*").mock(
            side_effect=[
                ok([PROJECT_BODY], headers={"Freshness": "fresh", "Link": f'<{PROJECTS}?page=2>; rel="next"'}),
                ok([PROJECT_BODY], headers={"Freshness": "invalid", "Link": f'<{PROJECTS}?page=3>; rel="next"'}),
                ok([PROJECT_BODY], headers={"Freshness": "fresh"}),
            ]
        )
        with pytest.raises(NotConfirmedError) as raised:
            await c.for_account(999).projects.list(request_options=RequestOptions(freshness="require"))
        assert raised.value.freshness == "invalid"
        assert pages.call_count == 2
        assert all(call.request.headers["fresh-after"] == "v1.live" for call in pages.calls)
        # invalid dropped the tokens that page carried.
        assert c.fresh_after.tokens() == []

    @pytest.mark.asyncio
    async def test_a_confirmed_create_under_an_app_executor_is_idempotent_with_its_retry_block(self):
        ex = AsyncRecording(lambda r: reply(TODO_BODY, 201, {"Idempotency-Key-Honored": "?1"}))
        c = AsyncClient(executor=ex, config=config())
        todos = c.for_account(999).todos
        await todos.create(todolist_id=67890, content="a")
        await todos.create(todolist_id=67890, content="b")
        first, second = ex.requests
        assert MINTED.fullmatch(_headers(first)["idempotency-key"][0])
        assert first.idempotent is False and first.retry_policy.max_attempts == 1
        assert second.idempotent is True
        assert second.retry_policy.max_attempts == 3
        assert second.retry_policy.retry_on == frozenset({429, 503})

    @pytest.mark.asyncio
    async def test_tokens_through_an_app_executor(self):
        def answer(request):
            return reply(PROJECT_BODY, headers={"Fresh-After": "v1.x"} if request.method == "PUT" else None)

        ex = AsyncRecording(answer)
        projects = AsyncClient(executor=ex, config=config()).for_account(999).projects
        await projects.update(project_id=12345, name="x")
        await projects.get(project_id=12345)
        put, get = (_headers(r) for r in ex.requests)
        assert "fresh-after" not in put
        assert get["fresh-after"] == ["v1.x"]
        assert get["cache-control"] == ["no-cache"]


class TestTheConfirming409:
    """SPEC section 13 "Retry": the 409 joins retry_on for a confirmed create only."""

    def _confirming_409(self, request: httpx.Request) -> httpx.Response:
        key = request.headers["idempotency-key"]
        return httpx.Response(409, json={"error": "in progress"}, headers={"Idempotency-Key": key})

    @respx.mock
    def test_an_idempotent_post_with_a_callers_key_does_not_retry_it_on_either_stack(self):
        options = RequestOptions(headers={"Idempotency-Key": '"k"'})
        for c in (client(), Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())):
            route = respx.post(COMPLETION).mock(side_effect=self._confirming_409)
            with pytest.raises(BasecampError):
                c.for_account(999).todos.complete(todo_id=111, request_options=options)
            assert route.call_count == 1
            respx.reset()

    @pytest.mark.asyncio
    @respx.mock
    async def test_an_idempotent_post_with_a_callers_key_does_not_retry_it_async(self):
        options = RequestOptions(headers={"Idempotency-Key": '"k"'})
        executor = AsyncDefaultExecutor(access_token="t", config=config())
        for c in (AsyncClient(access_token="t", config=config()), AsyncClient(executor=executor, config=config())):
            route = respx.post(COMPLETION).mock(side_effect=self._confirming_409)
            with pytest.raises(BasecampError):
                await c.for_account(999).todos.complete(todo_id=111, request_options=options)
            assert route.call_count == 1
            respx.reset()

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_confirmed_create_retries_a_confirming_409_async(self):
        c = AsyncClient(access_token="t", config=config())
        route = respx.post(TODOS).mock(
            side_effect=[honored(), self._confirming_409, httpx.Response(201, json=TODO_BODY)]
        )
        todos = c.for_account(999).todos
        await todos.create(todolist_id=67890, content="confirm")
        await todos.create(todolist_id=67890, content="a")
        assert route.call_count == 3


FOREIGN = "https://storage.example.net"


class TestOnlyTheApiOriginCounts:
    """SPEC section 13 "Capture" and "Confirmation": judged by the URL the response answered."""

    def test_a_read_an_executor_redirected_off_origin_is_unknown_under_require_and_not_captured(self):
        def answer(request):
            return ExecutorResponse(
                status=200,
                headers={"Content-Type": "application/json", "Freshness": "fresh", "Fresh-After": "v1.foreign"},
                body=json.dumps(PROJECT_BODY).encode(),
                url=f"{FOREIGN}/999/projects/12345.json",
            )

        c = Client(executor=Recording(answer), config=config())
        c.fresh_after.absorb("v1.live")
        with pytest.raises(NotConfirmedError) as raised:
            c.for_account(999).projects.get(project_id=12345, request_options=RequestOptions(freshness="require"))
        assert raised.value.freshness == "unknown"
        assert c.fresh_after.tokens() == ["v1.live"]

    def test_a_redirected_invalid_drops_nothing(self):
        def answer(request):
            return ExecutorResponse(
                status=200,
                headers={"Content-Type": "application/json", "Freshness": "invalid"},
                body=json.dumps(PROJECT_BODY).encode(),
                url=f"{FOREIGN}/x",
            )

        c = Client(executor=Recording(answer), config=config())
        c.fresh_after.absorb("v1.live")
        c.for_account(999).projects.get(project_id=12345)
        assert c.fresh_after.tokens() == ["v1.live"]

    def test_a_foreign_echo_confirms_nothing(self):
        def answer(request):
            key = _headers(request)["idempotency-key"][0]
            return ExecutorResponse(
                status=201,
                headers={"Content-Type": "application/json", "Idempotency-Key": key, "Idempotency-Key-Honored": "?1"},
                body=json.dumps(TODO_BODY).encode(),
                url=f"{FOREIGN}/todos/111.json",
            )

        ex = Recording(answer)
        todos = Client(executor=ex, config=config()).for_account(999).todos
        todos.create(todolist_id=67890, content="a")
        todos.create(todolist_id=67890, content="b")
        assert ex.requests[1].idempotent is False

    @respx.mock
    def test_the_direct_stack_judges_an_off_origin_read_unknown(self):
        c = client()
        respx.get("http://localhost:9999/x").mock(return_value=ok(headers={"Freshness": "fresh"}))
        with pytest.raises(NotConfirmedError) as raised:
            c.http.get("http://localhost:9999/x", request_options=RequestOptions(freshness="require"))
        assert raised.value.freshness == "unknown"

    @respx.mock
    def test_download_hop_two_carries_no_token_and_is_not_captured(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        hop1 = respx.get(f"{BASE}/999/blobs/abcd/download/logo.png").mock(
            return_value=httpx.Response(302, headers={"Location": f"{FOREIGN}/signed/logo.png"})
        )
        hop2 = respx.get(f"{FOREIGN}/signed/logo.png").mock(
            return_value=httpx.Response(
                200, content=b"pixels", headers={"Fresh-After": "v1.foreign", "Freshness": "invalid"}
            )
        )
        c.for_account(999).download_url(f"{BASE}/999/blobs/abcd/download/logo.png")
        assert hop1.calls.last.request.headers["fresh-after"] == "v1.live"
        assert "fresh-after" not in hop2.calls.last.request.headers
        assert c.fresh_after.tokens() == ["v1.live"]
