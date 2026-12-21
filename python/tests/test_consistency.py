"""Read-your-writes tokens (SPEC section 13): what the fixtures can't reach.

Idempotency keys are tests/test_idempotency_keys.py. The conformance fixture
(read_your_writes.json) runs one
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
from basecamp.errors import BasecampError, UsageError

BASE = "https://3.basecampapi.com"
PROJECT = f"{BASE}/999/projects/12345.json"
PROJECTS = f"{BASE}/999/projects.json"
PROJECT_BODY = {
    "id": 12345,
    "status": "active",
    "created_at": "2025-01-01T00:00:00Z",
    "updated_at": "2025-01-01T00:00:00Z",
    "name": "P",
    "url": f"{BASE}/999/projects/12345.json",
    "app_url": "https://3.basecamp.com/999/projects/12345",
}

# SPEC section 13 "Attach": a read whose caller headers carry only-if-cached is
# cache-only, so it carries no Fresh-After. Name and directive in odd case, the
# directive not first, as the SDK parses it everywhere else.
CALLER_CACHE_ONLY = RequestOptions(headers={"cache-control": "max-age=0, Only-If-Cached"})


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

    def test_absorb_replaces_nothing(self):
        jar = FreshAfterJar()
        jar.capture(httpx.Headers({"Fresh-After": "v1.write"}))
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
        jar.capture(httpx.Headers({"Fresh-After": "v1.second"}))
        jar.capture(httpx.Headers({"Fresh-After": "v1.first"}))
        assert jar.tokens() == ["v1.second", "v1.first"]

    def test_a_later_token_replaces_no_earlier_one(self):
        jar = FreshAfterJar()
        jar.capture(httpx.Headers({"Fresh-After": "v1.a"}))
        jar.capture(httpx.Headers({"Fresh-After": "v1.b"}))
        assert jar.tokens() == ["v1.a", "v1.b"]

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
                jar.capture(httpx.Headers({"Fresh-After": f"v1.c{n}-{i}"}))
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
        e = NotConfirmedError(freshness="stale", http_status=200)
        assert isinstance(e, BasecampError)
        # Identity is the class; the code stays inside the closed ErrorCode.
        assert e.code == basecamp.ErrorCode.API
        assert e.exit_code == basecamp.ExitCode.API
        assert e.retryable is False
        assert (e.freshness, e.http_status) == ("stale", 200)
        assert basecamp.NotConfirmedError is NotConfirmedError


# -- the default executor under a client ----------------------------------------


class TestDefaultExecutorUnderAClient:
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

    @respx.mock
    def test_a_callers_only_if_cached_carries_no_fresh_after(self):
        c = Client(executor=DefaultExecutor(access_token="t", config=config()), config=config())
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects
        projects.update(project_id=12345, name="x")
        projects.get(project_id=12345, request_options=CALLER_CACHE_ONLY)
        sent = reads.calls.last.request.headers
        assert "fresh-after" not in sent
        assert sent.get_list("cache-control") == ["max-age=0, Only-If-Cached"]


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

    def test_require_under_an_executor(self):
        ex = Recording(lambda r: reply(PROJECT_BODY, headers={"Freshness": "stale"}))
        with pytest.raises(NotConfirmedError) as raised:
            Client(executor=ex, config=config()).for_account(999).projects.get(
                project_id=12345, request_options=RequestOptions(freshness="require")
            )
        assert raised.value.freshness == "stale"
        assert ex.requests[0].request_options.freshness == "require"

    def test_an_unrecognised_freshness_drops_nothing(self):
        def answer(request):
            if request.method == "PUT":
                return reply(PROJECT_BODY, headers={"Fresh-After": "v1.x"})
            return reply(PROJECT_BODY, headers={"Freshness": "invalid"})

        c = Client(executor=Recording(answer), config=config())
        projects = c.for_account(999).projects
        projects.update(project_id=12345, name="x")
        projects.get(project_id=12345)
        assert c.fresh_after.tokens() == ["v1.x"]

    def test_a_callers_only_if_cached_carries_no_fresh_after(self):
        def answer(request):
            return reply(PROJECT_BODY, headers={"Fresh-After": "v1.x"} if request.method == "PUT" else None)

        ex = Recording(answer)
        projects = Client(executor=ex, config=config()).for_account(999).projects
        projects.update(project_id=12345, name="x")
        projects.get(project_id=12345, request_options=CALLER_CACHE_ONLY)
        get = _headers(ex.requests[-1])
        assert "fresh-after" not in get
        assert get["cache-control"] == ["max-age=0, Only-If-Cached"]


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

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_callers_only_if_cached_carries_no_fresh_after(self):
        c = AsyncClient(access_token="t", config=config())
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects
        await projects.update(project_id=12345, name="x")
        await projects.get(project_id=12345, request_options=CALLER_CACHE_ONLY)
        sent = reads.calls.last.request.headers
        assert "fresh-after" not in sent
        assert sent.get_list("cache-control") == ["max-age=0, Only-If-Cached"]

    @pytest.mark.asyncio
    @respx.mock
    async def test_a_callers_only_if_cached_carries_no_fresh_after_through_the_async_default_executor(self):
        c = AsyncClient(executor=AsyncDefaultExecutor(access_token="t", config=config()), config=config())
        respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.tok"}))
        reads = respx.get(PROJECT).mock(return_value=ok())
        projects = c.for_account(999).projects
        await projects.update(project_id=12345, name="x")
        await projects.get(project_id=12345, request_options=CALLER_CACHE_ONLY)
        assert "fresh-after" not in reads.calls.last.request.headers


class AsyncRecording(Recording):
    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:  # type: ignore[override]
        self.requests.append(request)
        return self.answer(request)


class TestAsyncTwins:
    """The async stack is a hand copy of the sync one: each behaviour it must keep, run through it."""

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
        assert raised.value.freshness == "unknown"
        assert pages.call_count == 2
        assert all(call.request.headers["fresh-after"] == "v1.live" for call in pages.calls)
        # An unrecognised Freshness drops nothing.
        assert c.fresh_after.tokens() == ["v1.live"]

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

    @pytest.mark.asyncio
    async def test_a_callers_only_if_cached_carries_no_fresh_after_through_an_app_executor(self):
        def answer(request):
            return reply(PROJECT_BODY, headers={"Fresh-After": "v1.x"} if request.method == "PUT" else None)

        ex = AsyncRecording(answer)
        projects = AsyncClient(executor=ex, config=config()).for_account(999).projects
        await projects.update(project_id=12345, name="x")
        await projects.get(project_id=12345, request_options=CALLER_CACHE_ONLY)
        assert "fresh-after" not in _headers(ex.requests[-1])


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

    def test_a_redirected_answer_drops_nothing(self):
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
            return_value=httpx.Response(200, content=b"pixels", headers={"Fresh-After": "v1.foreign"})
        )
        c.for_account(999).download_url(f"{BASE}/999/blobs/abcd/download/logo.png")
        assert hop1.calls.last.request.headers["fresh-after"] == "v1.live"
        assert "fresh-after" not in hop2.calls.last.request.headers
        assert c.fresh_after.tokens() == ["v1.live"]


# -- a configure hook that makes a read cache-only ---------------------------------

# Python's default stack has no HTTP cache: a respx route stands in for the
# store, answering the request whose configure hook added only-if-cached with
# a stored response that claims everything a live one could.
STORED = {"Fresh-After": "v1.from-a-store", "Freshness": "fresh", "Idempotency-Key-Honored": "?1"}
CACHE_ONLY_BY_CONFIGURE = RequestOptions(
    freshness="require", configure=lambda r: r.headers.__setitem__("Cache-Control", "only-if-cached")
)


class TestConfigureMakesItCacheOnly:
    """SPEC section 13: a read is cache-only by the request as configured, not by the options."""

    @respx.mock
    def test_it_captures_nothing_changes_no_support_and_fails_require(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        reads = respx.get(PROJECT).mock(return_value=ok(headers=STORED))
        with pytest.raises(NotConfirmedError) as raised:
            c.for_account(999).projects.get(project_id=12345, request_options=CACHE_ONLY_BY_CONFIGURE)
        assert reads.calls.last.request.headers.get_list("cache-control") == ["only-if-cached"]
        assert raised.value.freshness == "unknown"
        assert c.fresh_after.tokens() == ["v1.live"]
        assert c.http._consistency.support == "unknown"

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_it_captures_nothing_changes_no_support_and_fails_require(self):
        c = AsyncClient(access_token="t", config=config())
        c.fresh_after.absorb("v1.live")
        reads = respx.get(PROJECT).mock(return_value=ok(headers=STORED))
        with pytest.raises(NotConfirmedError) as raised:
            await c.for_account(999).projects.get(project_id=12345, request_options=CACHE_ONLY_BY_CONFIGURE)
        assert reads.calls.last.request.headers.get_list("cache-control") == ["only-if-cached"]
        assert raised.value.freshness == "unknown"
        assert c.fresh_after.tokens() == ["v1.live"]
        assert c.http._consistency.support == "unknown"


class TestDownloadHopOne:
    """SPEC section 13 "Support, per origin": hop 1 is an API-origin response like any other."""

    HOP1 = f"{BASE}/999/blobs/abcd/download/logo.png"
    HOP2 = f"{FOREIGN}/signed/logo.png"

    @respx.mock
    def test_hop_one_captures_its_token_and_tells_key_support(self):
        c = client()
        respx.get(self.HOP1).mock(
            return_value=httpx.Response(
                302, headers={"Location": self.HOP2, "Fresh-After": "v1.hop1", "Idempotency-Key-Honored": "?1"}
            )
        )
        respx.get(self.HOP2).mock(return_value=httpx.Response(200, content=b"pixels"))
        c.for_account(999).download_url(self.HOP1)
        assert c.fresh_after.tokens() == ["v1.hop1"]
        assert c.http._consistency.support == "honoured"

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_hop_one_captures_its_token_and_tells_key_support(self):
        c = AsyncClient(access_token="t", config=config())
        respx.get(self.HOP1).mock(
            return_value=httpx.Response(
                302, headers={"Location": self.HOP2, "Fresh-After": "v1.hop1", "Idempotency-Key-Honored": "?1"}
            )
        )
        respx.get(self.HOP2).mock(return_value=httpx.Response(200, content=b"pixels"))
        await c.for_account(999).download_url(self.HOP1)
        assert c.fresh_after.tokens() == ["v1.hop1"]
        assert c.http._consistency.support == "honoured"

    def test_hop_one_through_an_app_executor_captures_and_tells_key_support(self):
        def answer(request):
            return ExecutorResponse(
                status=302,
                headers={"Location": self.HOP2, "Fresh-After": "v1.hop1", "Idempotency-Key-Honored": "?1"},
                body=b"",
            )

        c = Client(executor=Recording(answer), config=config())
        with respx.mock:
            respx.get(self.HOP2).mock(return_value=httpx.Response(200, content=b"pixels"))
            c.for_account(999).download_url(self.HOP1)
        assert c.fresh_after.tokens() == ["v1.hop1"]
        assert c.http._consistency.support == "honoured"


# -- only a read can be cache-only ---------------------------------------------------

# SPEC section 13: only a GET or HEAD is cache-only. A write that carries a
# caller's (or a configure hook's) only-if-cached went to the origin: its
# answer's token is captured, and the directive still goes out unchanged.
WRITE_CACHE_ONLY_BY_CONFIGURE = RequestOptions(
    configure=lambda r: r.headers.__setitem__("Cache-Control", "only-if-cached")
)
WRITE_CACHE_ONLY = pytest.mark.parametrize(
    "options", [CALLER_CACHE_ONLY, WRITE_CACHE_ONLY_BY_CONFIGURE], ids=["header", "configure"]
)


def _put_answer(request):
    return reply(PROJECT_BODY, headers={"Fresh-After": "v1.write"} if request.method == "PUT" else None)


class TestAWriteIsNeverCacheOnly:
    @WRITE_CACHE_ONLY
    @respx.mock
    def test_a_put_with_only_if_cached_captures_its_token(self, options):
        c = client()
        put = respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.write"}))
        c.for_account(999).projects.update(project_id=12345, name="x", request_options=options)
        assert "only-if-cached" in put.calls.last.request.headers["cache-control"].lower()
        assert c.fresh_after.tokens() == ["v1.write"]

    @WRITE_CACHE_ONLY
    @pytest.mark.asyncio
    @respx.mock
    async def test_async_a_put_with_only_if_cached_captures_its_token(self, options):
        c = AsyncClient(access_token="t", config=config())
        put = respx.put(PROJECT).mock(return_value=ok(headers={"Fresh-After": "v1.write"}))
        await c.for_account(999).projects.update(project_id=12345, name="x", request_options=options)
        assert "only-if-cached" in put.calls.last.request.headers["cache-control"].lower()
        assert c.fresh_after.tokens() == ["v1.write"]

    def test_through_an_app_executor_a_put_with_only_if_cached_captures_its_token(self):
        ex = Recording(_put_answer)
        c = Client(executor=ex, config=config())
        c.for_account(999).projects.update(project_id=12345, name="x", request_options=CALLER_CACHE_ONLY)
        assert c.fresh_after.tokens() == ["v1.write"]

    @pytest.mark.asyncio
    async def test_async_through_an_app_executor_a_put_with_only_if_cached_captures_its_token(self):
        ex = AsyncRecording(_put_answer)
        c = AsyncClient(executor=ex, config=config())
        await c.for_account(999).projects.update(project_id=12345, name="x", request_options=CALLER_CACHE_ONLY)
        assert c.fresh_after.tokens() == ["v1.write"]

    @respx.mock
    def test_a_post_with_only_if_cached_captures_its_token(self):
        c = client()
        respx.post(PROJECTS).mock(return_value=ok(status=201, headers={"Fresh-After": "v1.created"}))
        c.for_account(999).projects.create(name="x", request_options=CALLER_CACHE_ONLY)
        assert c.fresh_after.tokens() == ["v1.created"]


# -- an edit's read keeps the caller's freshness --------------------------------------

TODO = f"{BASE}/999/todos/1.json"
TODO_BODY = {"id": 1, "content": "c", "description": "", "assignees": [], "completion_subscribers": []}


class TestAnEditsReadKeepsTheCallersFreshness:
    """SPEC section 18 rule 7: an edit's read swaps only Cache-Control; freshness still governs it."""

    @respx.mock
    def test_omit_sends_no_fresh_after_on_the_read(self):
        c = client()
        c.fresh_after.absorb("v1.live")
        read = respx.get(TODO).mock(return_value=ok(TODO_BODY))
        respx.put(TODO).mock(return_value=ok(TODO_BODY))
        with c.for_account(999).todos.edit(todo_id=1, request_options=RequestOptions(freshness="omit")) as todo:
            todo.content = "x"
        assert "fresh-after" not in read.calls.last.request.headers
        assert read.calls.last.request.headers["cache-control"] == "no-cache"

    @respx.mock
    def test_require_fails_a_read_not_confirmed_fresh_and_writes_nothing(self):
        c = client()
        respx.get(TODO).mock(return_value=ok(TODO_BODY))
        write = respx.put(TODO).mock(return_value=ok(TODO_BODY))
        edit = c.for_account(999).todos.edit(todo_id=1, request_options=RequestOptions(freshness="require"))
        with pytest.raises(NotConfirmedError), edit as todo:
            todo.content = "x"
        assert write.call_count == 0

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_omit_sends_no_fresh_after_on_the_read(self):
        c = AsyncClient(access_token="t", config=config())
        c.fresh_after.absorb("v1.live")
        read = respx.get(TODO).mock(return_value=ok(TODO_BODY))
        respx.put(TODO).mock(return_value=ok(TODO_BODY))
        async with c.for_account(999).todos.edit(todo_id=1, request_options=RequestOptions(freshness="omit")) as todo:
            todo.content = "x"
        assert "fresh-after" not in read.calls.last.request.headers

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_require_fails_a_read_not_confirmed_fresh_and_writes_nothing(self):
        c = AsyncClient(access_token="t", config=config())
        respx.get(TODO).mock(return_value=ok(TODO_BODY))
        write = respx.put(TODO).mock(return_value=ok(TODO_BODY))
        with pytest.raises(NotConfirmedError):
            async with c.for_account(999).todos.edit(
                todo_id=1, request_options=RequestOptions(freshness="require")
            ) as todo:
                todo.content = "x"
        assert write.call_count == 0
