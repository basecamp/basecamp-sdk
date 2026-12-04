"""Page siblings take request options as their walking methods do (SPEC section 13
Per-Call Request Options, section 8 Single-Page Reads)."""

from __future__ import annotations

import inspect
import json

import httpx
import pytest

from basecamp import (
    AsyncClient,
    CacheMissError,
    Client,
    Config,
    ExecutorResponse,
    RequestOptions,
)

BASE = "https://3.basecampapi.com"
FAST = Config(base_url=BASE, max_retries=1, base_delay=0.001, max_jitter=0.0)
NEXT = f"{BASE}/999/projects.json?page=2"


def _ok(body, link=None):
    headers = {"Content-Type": "application/json"}
    if link:
        headers["Link"] = f'<{link}>; rel="next"'
    return ExecutorResponse(status=200, headers=headers, body=json.dumps(body).encode())


class _Executor:
    def __init__(self, *answers):
        self.answers = list(answers)
        self.requests = []

    def execute(self, request):
        self.requests.append(request)
        return self.answers.pop(0)


class _AsyncExecutor(_Executor):
    async def execute(self, request):  # type: ignore[override]
        return super().execute(request)


def _options(**extra):
    return RequestOptions(headers={"X-Page-Tag": "p", **extra}, values={"trace": "t-1"})


def _carried(request, options):
    assert request.request_options is options
    assert request.headers["X-Page-Tag"] == "p"


class TestSignature:
    def test_every_page_sibling_takes_request_options_as_its_walk_does(self):
        import basecamp.generated.services as package

        siblings = [
            (cls, name, fn)
            for _, cls in inspect.getmembers(package, inspect.isclass)
            if cls.__module__.startswith("basecamp.generated.services.") and not cls.__module__.endswith("_base")
            for name, fn in vars(cls).items()
            if inspect.isfunction(fn) and "continuation" in inspect.signature(fn).parameters
        ]
        assert siblings
        for cls, name, fn in siblings:
            last = list(inspect.signature(fn).parameters.values())[-1]
            assert (last.name, last.kind, last.default) == (
                "request_options",
                inspect.Parameter.KEYWORD_ONLY,
                None,
            ), f"{cls.__name__}.{name}"
            walk = vars(cls)[name.removesuffix("_page")] if name.endswith("_page") else None
            if walk is not None:
                walk_last = list(inspect.signature(walk).parameters.values())[-1]
                assert walk_last.annotation == last.annotation, f"{cls.__name__}.{name}"


class TestAppExecutor:
    def test_first_page_carries_the_options(self):
        ex = _Executor(_ok([{"id": 1}], NEXT))
        options = _options()
        page = Client(executor=ex, config=FAST).for_account("999").projects.list_page(request_options=options)
        assert page.next == NEXT
        _carried(ex.requests[0], options)

    def test_a_continuation_carries_the_options(self):
        ex = _Executor(_ok([{"id": 2}]))
        options = _options()
        Client(executor=ex, config=FAST).for_account("999").projects.list_page(
            continuation=NEXT, request_options=options
        )
        assert ex.requests[0].url == NEXT
        _carried(ex.requests[0], options)

    def test_a_wrapped_sibling_carries_the_options(self):
        ex = _Executor(_ok({"person": {"id": 1, "name": "x"}, "events": []}))
        options = _options()
        Client(executor=ex, config=FAST).for_account("999").reports.person_progress_page(
            person_id=1, request_options=options
        )
        _carried(ex.requests[0], options)

    def test_a_cache_only_page_read_is_a_cache_miss(self):
        ex = _Executor(ExecutorResponse(status=504))
        options = _options(**{"Cache-Control": "only-if-cached"})
        with pytest.raises(CacheMissError):
            Client(executor=ex, config=FAST).for_account("999").projects.list_page(request_options=options)
        assert ex.requests[0].headers["Cache-Control"] == "only-if-cached"
        _carried(ex.requests[0], options)

    @pytest.mark.asyncio
    async def test_async_first_page_carries_the_options(self):
        ex = _AsyncExecutor(_ok([{"id": 1}], NEXT))
        options = _options()
        await AsyncClient(executor=ex, config=FAST).for_account("999").projects.list_page(request_options=options)
        _carried(ex.requests[0], options)

    @pytest.mark.asyncio
    async def test_async_cache_only_page_read_is_a_cache_miss(self):
        ex = _AsyncExecutor(ExecutorResponse(status=504))
        options = _options(**{"Cache-Control": "only-if-cached"})
        with pytest.raises(CacheMissError):
            await AsyncClient(executor=ex, config=FAST).for_account("999").projects.list_page(request_options=options)
        _carried(ex.requests[0], options)


class TestDefaultStack:
    def test_headers_and_configure_reach_the_page_request(self):
        seen = []

        def handler(request):
            seen.append(request)
            return httpx.Response(200, json=[{"id": 1}])

        configured = []
        options = RequestOptions(
            headers={"X-Page-Tag": "p", "Cache-Control": "no-cache"}, configure=lambda r: configured.append(r.url)
        )
        client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
        client.for_account("999").projects.list_page(continuation=NEXT, request_options=options)
        assert len(seen) == 1
        assert seen[0].headers["X-Page-Tag"] == "p"
        assert seen[0].headers["Cache-Control"] == "no-cache"
        assert [str(u) for u in configured] == [NEXT]

    def test_a_cache_only_page_read_is_a_cache_miss_sent_once(self):
        seen = []
        client = Client(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: seen.append(r) or httpx.Response(504)),
        )
        with pytest.raises(CacheMissError):
            client.for_account("999").projects.list_page(
                request_options=RequestOptions(headers={"Cache-Control": "only-if-cached"})
            )
        assert len(seen) == 1
