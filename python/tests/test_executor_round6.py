"""Round-6 review fixes: the default executor honours a hand-built request's policy,
stream bodies are closed, and request-options misuse is a UsageError."""

from __future__ import annotations

import httpx
import pytest

from basecamp import (
    AsyncDefaultExecutor,
    Client,
    Config,
    DefaultExecutor,
    ExecutorRequest,
    RequestBody,
    RequestOptions,
    RetryPolicy,
    UsageError,
)

BASE = "https://3.basecampapi.com"
CONFIG = Config(base_url=BASE, max_retries=3, base_delay=0.001, max_jitter=0.0)
URL = f"{BASE}/1/buckets/2/todos/3.json"
POLICY = RetryPolicy(max_attempts=3, retry_on=frozenset({503}), base_delay_ms=1, backoff="constant")


def _flaky(sent):
    def handler(request):
        sent.append(request.method)
        return httpx.Response(503) if len(sent) < 3 else httpx.Response(200, json={})

    return handler


def _put(*, idempotent, policy):
    return ExecutorRequest(
        method="PUT",
        url=URL,
        headers={"Content-Type": "application/json"},
        body=RequestBody.from_bytes(b"{}", content_type="application/json"),
        idempotent=idempotent,
        retry_policy=policy,
    )


class TestHandBuiltIdempotentRequestRetries:
    """SPEC section 13 item 2: the policy it is handed, or the client default, gated on idempotent."""

    @pytest.mark.parametrize("policy", [POLICY, None], ids=["its-policy", "client-default"])
    def test_an_idempotent_put_with_no_operation_is_retried(self, policy):
        sent = []
        ex = DefaultExecutor(access_token="t", config=CONFIG, transport=httpx.MockTransport(_flaky(sent)))
        assert ex.execute(_put(idempotent=True, policy=policy)).status == 200
        assert sent == ["PUT"] * 3

    def test_a_non_idempotent_put_is_sent_once_whatever_its_policy(self):
        sent = []
        ex = DefaultExecutor(access_token="t", config=CONFIG, transport=httpx.MockTransport(_flaky(sent)))
        assert ex.execute(_put(idempotent=False, policy=POLICY)).status == 503
        assert sent == ["PUT"]

    @pytest.mark.asyncio
    @pytest.mark.parametrize("policy", [POLICY, None], ids=["its-policy", "client-default"])
    async def test_async_an_idempotent_put_with_no_operation_is_retried(self, policy):
        sent = []
        ex = AsyncDefaultExecutor(access_token="t", config=CONFIG, transport=httpx.MockTransport(_flaky(sent)))
        assert (await ex.execute(_put(idempotent=True, policy=policy))).status == 200
        assert sent == ["PUT"] * 3


class _Closing:
    def __init__(self, chunks):
        self.chunks = list(chunks)
        self.closed = False

    def __iter__(self):
        return iter(self.chunks)

    def close(self):
        self.closed = True


class _AsyncClosing:
    def __init__(self, chunks):
        self.chunks = list(chunks)
        self.closed = False

    def __aiter__(self):
        return self._gen()

    async def _gen(self):
        for c in self.chunks:
            yield c

    async def aclose(self):
        self.closed = True


class TestStreamBodiesAreClosed:
    def _body(self, streams, make):
        def opener():
            streams.append(make())
            return streams[-1]

        return RequestBody.from_stream(opener, content_type="application/octet-stream")

    def test_chunks_closes_each_stream_it_opens(self):
        streams = []
        body = self._body(streams, lambda: _Closing([b"ab", b"c"]))
        assert b"".join(body.chunks()) == b"abc"
        assert b"".join(body.chunks()) == b"abc"
        assert [s.closed for s in streams] == [True, True]

    def test_read_closes_the_stream(self):
        streams = []
        assert self._body(streams, lambda: _Closing([b"x"])).read() == b"x"
        assert streams[0].closed

    def test_an_abandoned_send_closes_the_stream(self):
        streams = []
        chunks = self._body(streams, lambda: _Closing([b"a", b"b"])).chunks()
        next(chunks)
        chunks.close()
        assert streams[0].closed

    def test_a_file_from_open_is_closed_after_an_upload(self, tmp_path):
        path = tmp_path / "big.bin"
        path.write_bytes(b"z" * 10)
        opened = []

        def opener():
            opened.append(open(path, "rb"))  # noqa: SIM115 - the body owns it
            return opened[-1]

        seen = []

        def handler(request):
            seen.append(request.read())
            return httpx.Response(200, json={})

        ex = DefaultExecutor(access_token="t", config=CONFIG, transport=httpx.MockTransport(handler))
        body = RequestBody.from_stream(opener, content_type="application/octet-stream", length=10)
        ex.execute(ExecutorRequest(method="POST", url=f"{BASE}/1/attachments.json", headers={}, body=body))
        assert seen == [b"z" * 10]
        assert opened and all(f.closed for f in opened)

    @pytest.mark.asyncio
    @pytest.mark.parametrize("make", [lambda: _Closing([b"a"]), lambda: _AsyncClosing([b"a"])], ids=["sync", "async"])
    async def test_achunks_closes_the_stream(self, make):
        streams = []
        body = self._body(streams, make)
        assert [c async for c in body.achunks()] == [b"a"]
        assert streams[0].closed


class TestRequestOptionsMisuseIsUsage:
    def test_headers_that_are_not_a_mapping(self):
        with pytest.raises(UsageError):
            RequestOptions(headers=[("X-Tag", "a")])  # type: ignore[arg-type]

    def test_configure_setting_a_non_string_method(self):
        def configure(request):
            request.method = None

        client = Client(
            access_token="t", config=CONFIG, transport=httpx.MockTransport(lambda r: httpx.Response(200, json=[]))
        )
        with pytest.raises(UsageError, match="method"):
            client.for_account("1").projects.list(request_options=RequestOptions(configure=configure))
