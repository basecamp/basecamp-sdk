"""SPEC section 6 RETRY_AFTER_CEILING_SECONDS: a Retry-After past 60 s is not waited out.

The response comes back as the error its status already maps to, carrying the
server's value, after one request; on_retry does not fire. Sleeps are recorded,
never taken, so the old behaviour shows as a recorded 86400 s wait and a second
request rather than a hang. Both transports carry their own retry loop, so both
are exercised.
"""

from __future__ import annotations

import httpx
import pytest
import respx

from basecamp import AsyncDefaultExecutor, Config, DefaultExecutor, ExecutorRequest
from basecamp._async_http import AsyncHttpClient
from basecamp._http import HttpClient
from basecamp.async_auth import AsyncBearerAuth, AsyncStaticTokenProvider
from basecamp.auth import BearerAuth, StaticTokenProvider
from basecamp.download import download_async, download_sync
from basecamp.errors import (
    MAX_RETRY_AFTER_SECONDS,
    RETRY_AFTER_CEILING_SECONDS,
    ApiError,
    ErrorCode,
    RateLimitError,
)
from basecamp.hooks import BasecampHooks

BASE = "https://3.basecampapi.com"
URL = f"{BASE}/test"
HOP1 = f"{BASE}/files/doc.pdf"
SIGNED = "https://signed.storage.com/doc.pdf"
RAW = "https://original.com/files/doc.pdf"


class RecordingHooks(BasecampHooks):
    def __init__(self):
        self.retries: list[float] = []

    def on_retry(self, info, attempt, error, delay):
        self.retries.append(delay)


def _config():
    return Config(base_url=BASE, max_retries=3, base_delay=0.001, max_jitter=0.0)


@pytest.fixture
def slept(monkeypatch):
    delays: list[float] = []

    async def record_async(d):
        delays.append(d)

    monkeypatch.setattr("basecamp._http.time.sleep", delays.append)
    monkeypatch.setattr("basecamp._async_http.asyncio.sleep", record_async)
    return delays


def _sync(hooks=None):
    return HttpClient(_config(), BearerAuth(StaticTokenProvider("t")), hooks or BasecampHooks())


def _async(hooks=None):
    return AsyncHttpClient(_config(), AsyncBearerAuth(AsyncStaticTokenProvider("t")), hooks or BasecampHooks())


# Each value parses past the ceiling; the second column is what retry_after reads.
PAST_CEILING = [
    ("86400", 86400),
    ("61", 61),
    ("99999999999", MAX_RETRY_AFTER_SECONDS),
    ("1" * 25, MAX_RETRY_AFTER_SECONDS),
    ("Fri, 31 Dec 9999 23:59:59 GMT", MAX_RETRY_AFTER_SECONDS),
]


def test_ceiling_is_sixty_seconds():
    assert RETRY_AFTER_CEILING_SECONDS == 60


class TestSync:
    @respx.mock
    @pytest.mark.parametrize(("header", "expected"), PAST_CEILING)
    def test_429_past_ceiling_is_one_request_and_a_rate_limit_error(self, slept, header, expected):
        route = respx.get(URL).mock(return_value=httpx.Response(429, headers={"Retry-After": header}))
        hooks = RecordingHooks()
        with pytest.raises(RateLimitError) as info:
            _sync(hooks).get("/test")
        assert route.call_count == 1
        assert info.value.code == ErrorCode.RATE_LIMIT
        assert info.value.retry_after == expected
        assert slept == []
        assert hooks.retries == []

    @respx.mock
    def test_503_past_ceiling_is_one_request_and_an_api_error(self, slept):
        route = respx.get(URL).mock(return_value=httpx.Response(503, headers={"Retry-After": "86400"}))
        with pytest.raises(ApiError) as info:
            _sync().get("/test")
        assert route.call_count == 1
        assert info.value.code == ErrorCode.API
        assert info.value.retry_after == 86400
        assert slept == []

    @respx.mock
    def test_60_is_waited_out(self, slept):
        route = respx.get(URL).mock(
            side_effect=[httpx.Response(429, headers={"Retry-After": "60"}), httpx.Response(200, json={})]
        )
        assert _sync().get("/test").status_code == 200
        assert route.call_count == 2
        assert slept == [60.0]

    @respx.mock
    def test_download_hop1_429_past_ceiling_is_one_request(self, slept):
        hop1 = respx.get(HOP1).mock(return_value=httpx.Response(429, headers={"Retry-After": "86400"}))
        config = _config()
        with pytest.raises(RateLimitError) as info:
            download_sync(RAW, http_client=HttpClient(config, BearerAuth(StaticTokenProvider("t"))), config=config)
        assert hop1.call_count == 1
        assert info.value.retry_after == 86400
        assert slept == []

    def test_default_executor_past_ceiling_is_one_request(self, slept):
        sent = []

        def handler(request):
            sent.append(request.method)
            return httpx.Response(429, headers={"Retry-After": "86400"})

        ex = DefaultExecutor(access_token="t", config=_config(), transport=httpx.MockTransport(handler))
        response = ex.execute(ExecutorRequest(method="GET", url=URL, headers={}, idempotent=True))
        assert response.status == 429
        assert sent == ["GET"]
        assert slept == []


class TestAsync:
    @respx.mock
    @pytest.mark.asyncio
    @pytest.mark.parametrize(("header", "expected"), PAST_CEILING)
    async def test_429_past_ceiling_is_one_request_and_a_rate_limit_error(self, slept, header, expected):
        route = respx.get(URL).mock(return_value=httpx.Response(429, headers={"Retry-After": header}))
        hooks = RecordingHooks()
        with pytest.raises(RateLimitError) as info:
            await _async(hooks).get("/test")
        assert route.call_count == 1
        assert info.value.retry_after == expected
        assert slept == []
        assert hooks.retries == []

    @respx.mock
    @pytest.mark.asyncio
    async def test_503_past_ceiling_is_one_request_and_an_api_error(self, slept):
        route = respx.get(URL).mock(return_value=httpx.Response(503, headers={"Retry-After": "86400"}))
        with pytest.raises(ApiError) as info:
            await _async().get("/test")
        assert route.call_count == 1
        assert info.value.code == ErrorCode.API
        assert info.value.retry_after == 86400
        assert slept == []

    @respx.mock
    @pytest.mark.asyncio
    async def test_60_is_waited_out(self, slept):
        route = respx.get(URL).mock(
            side_effect=[httpx.Response(429, headers={"Retry-After": "60"}), httpx.Response(200, json={})]
        )
        assert (await _async().get("/test")).status_code == 200
        assert route.call_count == 2
        assert slept == [60.0]

    @respx.mock
    @pytest.mark.asyncio
    async def test_download_hop1_429_past_ceiling_is_one_request(self, slept):
        hop1 = respx.get(HOP1).mock(return_value=httpx.Response(429, headers={"Retry-After": "86400"}))
        config = _config()
        http = AsyncHttpClient(config, AsyncBearerAuth(AsyncStaticTokenProvider("t")))
        with pytest.raises(RateLimitError) as info:
            await download_async(RAW, http_client=http, config=config)
        assert hop1.call_count == 1
        assert info.value.retry_after == 86400
        assert slept == []

    @pytest.mark.asyncio
    async def test_default_executor_past_ceiling_is_one_request(self, slept):
        sent = []

        def handler(request):
            sent.append(request.method)
            return httpx.Response(429, headers={"Retry-After": "86400"})

        ex = AsyncDefaultExecutor(access_token="t", config=_config(), transport=httpx.MockTransport(handler))
        response = await ex.execute(ExecutorRequest(method="GET", url=URL, headers={}, idempotent=True))
        assert response.status == 429
        assert sent == ["GET"]
        assert slept == []
