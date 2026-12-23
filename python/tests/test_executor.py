"""The request executor seam (SPEC section 13, "Request Executor")."""

from __future__ import annotations

import asyncio
import contextlib
import dataclasses
import json
import re
import threading
import time

import httpx
import pytest
import respx

import basecamp
from basecamp import (
    AsyncClient,
    AsyncDefaultExecutor,
    CacheMissError,
    Client,
    Config,
    DefaultExecutor,
    ExecutorCacheMiss,
    ExecutorRequest,
    ExecutorResponse,
    ExecutorTimeout,
    RequestBody,
    RequestOptions,
    RetryPolicy,
)
from basecamp.errors import ApiError, AuthError, NetworkError, RateLimitError, UsageError
from basecamp.hooks import BasecampHooks
from basecamp.testing import (
    _CACHE_PATH,
    _DOWNLOAD_PATH,
    _FAS_PATH,
    _HOLD_PROJECT,
    _LATE_PATH,
    _PROBE_PATH,
    _STORED_PATH,
    CASES,
    FAILED,
    NOT_APPLICABLE,
    PASSED,
    run_executor_conformance,
    run_executor_conformance_async,
)

BASE = "https://3.basecampapi.com"
FAST = Config(base_url=BASE, max_retries=3, base_delay=0.001, max_jitter=0.0)


class Recording:
    """An app executor: answers from a script, records every execute."""

    def __init__(self, *answers):
        self.answers = list(answers)
        self.requests: list[ExecutorRequest] = []

    def _next(self, request):
        self.requests.append(request)
        answer = self.answers.pop(0) if len(self.answers) > 1 else self.answers[0]
        if isinstance(answer, BaseException):
            raise answer
        if callable(answer):
            return answer(request)
        return answer

    def execute(self, request):
        return self._next(request)


class AsyncRecording(Recording):
    async def execute(self, request):  # type: ignore[override]
        return self._next(request)


def ok(body=None, status=200, headers=None, url=None):
    data = json.dumps(body if body is not None else {"id": 1}).encode()
    return ExecutorResponse(
        status=status, headers={"Content-Type": "application/json", **(headers or {})}, body=data, url=url
    )


class CountingProvider:
    """A refreshable token provider that must never be touched under an executor."""

    def __init__(self):
        self.reads = 0
        self.refreshes = 0

    def access_token(self):
        self.reads += 1
        return "token"

    def refresh(self):
        self.refreshes += 1
        return True

    @property
    def refreshable(self):
        return True


def account(executor, **kwargs):
    return Client(executor=executor, config=FAST, **kwargs).for_account("999")


# -- one execute per call, whatever comes back ---------------------------------


class TestOneSendPerCall:
    def test_a_503_get_is_executed_once(self):
        ex = Recording(ExecutorResponse(status=503))
        with pytest.raises(ApiError) as info:
            account(ex).projects.get(project_id=1)
        assert info.value.http_status == 503
        assert len(ex.requests) == 1

    def test_a_401_is_answered_once_and_the_token_provider_is_never_touched(self):
        provider = CountingProvider()
        ex = Recording(ExecutorResponse(status=401))
        with pytest.raises(AuthError):
            account(ex, token_provider=provider).projects.get(project_id=1)
        assert len(ex.requests) == 1
        assert provider.refreshes == 0
        assert provider.reads == 0
        assert "authorization" not in {k.lower() for k in ex.requests[0].headers}

    def test_a_thrown_error_is_executed_once_and_passes_through(self):
        # SPEC section 13: the executor's own errors are the app's.
        cause = ConnectionError("connection refused")
        ex = Recording(cause)
        with pytest.raises(ConnectionError) as info:
            account(ex).projects.get(project_id=1)
        assert len(ex.requests) == 1
        assert info.value is cause

    def test_a_put_503_is_executed_once(self):
        ex = Recording(ExecutorResponse(status=503))
        with pytest.raises(ApiError):
            account(ex).projects.update(project_id=1, name="n")
        assert len(ex.requests) == 1
        assert ex.requests[0].method == "PUT"
        assert ex.requests[0].idempotent is True

    def test_a_429_is_rate_limit_with_retry_after_and_executed_once(self):
        ex = Recording(ExecutorResponse(status=429, headers={"Retry-After": "7"}))
        with pytest.raises(RateLimitError) as info:
            account(ex).projects.get(project_id=1)
        assert info.value.retry_after == 7
        assert len(ex.requests) == 1

    def test_a_walk_is_one_execute_per_page(self):
        page2 = f"{BASE}/999/projects.json?page=2"
        ex = Recording(
            ok([{"id": 1}], headers={"Link": f'<{page2}>; rel="next"'}),
            ok([{"id": 2}]),
        )
        result = account(ex).projects.list()
        assert [p["id"] for p in result] == [1, 2]
        assert [r.url for r in ex.requests] == [f"{BASE}/999/projects.json", page2]

    def test_a_walk_resolves_the_next_link_against_the_executors_final_url(self):
        ex = Recording(
            ok([{"id": 1}], headers={"Link": '<?page=2>; rel="next"'}, url=f"{BASE}/999/moved/projects.json"),
            ok([{"id": 2}]),
        )
        account(ex).projects.list()
        assert ex.requests[1].url == f"{BASE}/999/moved/projects.json?page=2"


class TestTypedOutcomes:
    def test_cache_miss_maps_to_cache_miss_without_status(self):
        ex = Recording(ExecutorCacheMiss())
        with pytest.raises(CacheMissError) as info:
            account(ex).projects.get(project_id=1)
        assert (info.value.code, info.value.http_status, info.value.retryable) == ("cache_miss", None, False)
        assert info.value.exit_code == 11

    def test_timeout_maps_to_retryable_network(self):
        ex = Recording(ExecutorTimeout())
        with pytest.raises(NetworkError) as info:
            account(ex).projects.get(project_id=1)
        assert info.value.retryable is True
        assert len(ex.requests) == 1

    def test_a_504_answering_only_if_cached_is_cache_miss(self):
        ex = Recording(ExecutorResponse(status=504))
        with pytest.raises(CacheMissError) as info:
            account(ex).projects.get(
                project_id=1, request_options=RequestOptions(headers={"Cache-Control": "max-age=0, only-if-cached"})
            )
        assert (info.value.http_status, info.value.retryable) == (504, False)

    def test_a_lowercase_only_if_cached_header_counts(self):
        ex = Recording(ExecutorResponse(status=504))
        with pytest.raises(CacheMissError):
            account(ex).projects.get(
                project_id=1, request_options=RequestOptions(headers={"cache-control": "only-if-cached"})
            )

    def test_a_504_without_only_if_cached_is_a_gateway_error(self):
        ex = Recording(ExecutorResponse(status=504))
        with pytest.raises(ApiError) as info:
            account(ex).projects.get(project_id=1)
        assert info.value.retryable is True

    def test_a_basecamp_error_from_the_executor_surfaces_unchanged(self):
        error = UsageError("refused by the app")
        ex = Recording(error)
        with pytest.raises(UsageError) as info:
            account(ex).projects.get(project_id=1)
        assert info.value is error

    def test_a_returned_non_response_is_usage(self):
        ex = Recording(lambda request: {"status": 200})
        with pytest.raises(UsageError):
            account(ex).projects.get(project_id=1)


class TestTheRequest:
    def test_a_json_write_carries_descriptive_and_caller_headers_and_bytes(self):
        ex = Recording(ok({"id": 5}, status=201))
        account(ex).projects.create(
            name="Launch", request_options=RequestOptions(headers={"X-Trace": "abc"}, values={"k": 1})
        )
        request = ex.requests[0]
        assert request.method == "POST"
        assert request.url == f"{BASE}/999/projects.json"
        headers = dict(request.headers)
        # A create carries the key the SDK minted for it (SPEC section 13 "Idempotency Keys").
        assert re.fullmatch(
            r'"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"', headers.pop("Idempotency-Key")
        )
        assert headers == {
            "User-Agent": basecamp.client.HttpClient.USER_AGENT,
            "Accept": "application/json",
            "Content-Type": "application/json",
            "X-Trace": "abc",
        }
        assert request.body is not None and request.body.kind == "bytes"
        assert json.loads(request.body.read()) == {"name": "Launch"}
        assert request.idempotent is False
        assert request.operation_id == "CreateProject"
        assert request.operation is not None and request.operation.service == "projects"
        assert request.request_options.values == {"k": 1}

    def test_a_get_has_no_body_and_is_idempotent(self):
        ex = Recording(ok())
        account(ex).projects.get(project_id=1)
        assert ex.requests[0].body is None
        assert ex.requests[0].idempotent is True
        assert "Content-Type" not in ex.requests[0].headers

    def test_a_post_the_behavior_model_marks_idempotent_says_so(self):
        ex = Recording(ExecutorResponse(status=204))
        account(ex).todos.complete(todo_id=1)
        assert (ex.requests[0].method, ex.requests[0].operation_id, ex.requests[0].idempotent) == (
            "POST",
            "CompleteTodo",
            True,
        )

    def test_the_operations_own_retry_policy_arrives(self):
        ex = Recording(ok(), ok(), ok(), ExecutorResponse(status=204))
        acct = account(ex)
        acct.projects.get(project_id=1)
        acct.projects.create(name="n")
        acct.projects.update(project_id=1, name="n")
        acct.todos.complete(todo_id=1)
        get, create, update, complete = (r.retry_policy for r in ex.requests)
        assert get == RetryPolicy(
            # The client's base delay (FAST: 1 ms), what the default stack waits.
            max_attempts=3,
            retry_on=frozenset({429, 503}),
            base_delay_ms=1,
            backoff="exponential",
        )
        # Not retry-eligible: the default stack sends a non-idempotent POST once.
        assert create.max_attempts == 1
        assert (update.max_attempts, complete.max_attempts) == (3, 3)
        # The executor was still called exactly once per call.
        assert len(ex.requests) == 4

    def test_a_download_hop_carries_the_download_retry_set(self):
        ex = Recording(ExecutorResponse(status=200, body=b"x"))
        account(ex).download_url(f"{BASE}/999/blobs/abc/download/x.txt")
        assert ex.requests[0].retry_policy.retry_on == frozenset({429, 502, 503, 504})

    def test_configure_is_refused_before_execute(self):
        ex = Recording(ok())
        with pytest.raises(UsageError):
            account(ex).projects.get(project_id=1, request_options=RequestOptions(configure=lambda r: None))
        assert ex.requests == []

    def test_an_owned_header_is_still_refused(self):
        with pytest.raises(UsageError):
            RequestOptions(headers={"Authorization": "Bearer x"})

    def test_a_streaming_upload_reaches_the_executor_as_given(self, tmp_path):
        path = tmp_path / "a.bin"
        path.write_bytes(b"x" * 1000)
        ex = Recording(ok({"attachable_sgid": "s"}))
        body = RequestBody.from_file(path, content_type="image/png")
        account(ex).attachments.create(body=body, name="a.bin")
        request = ex.requests[0]
        assert request.body is body
        assert request.headers["Content-Type"] == "image/png"
        assert request.body.length == 1000
        assert request.url == f"{BASE}/999/attachments.json?name=a.bin"

    def test_an_upload_takes_exactly_one_of_content_and_body(self):
        ex = Recording(ok())
        with pytest.raises(UsageError):
            account(ex).attachments.create(name="a")
        with pytest.raises(UsageError):
            account(ex).attachments.create(
                content=b"x", content_type="a/b", body=RequestBody.from_bytes(b"x"), name="a"
            )
        with pytest.raises(UsageError):
            account(ex).attachments.create(
                body=RequestBody.from_bytes(b"x", content_type="a/b"), content_type="c/d", name="a"
            )
        assert ex.requests == []

    def test_the_authorization_endpoint_does_not_go_through_an_executor(self):
        ex = Recording(ok())
        client = Client(executor=ex, config=FAST)
        with pytest.raises(UsageError):
            client.authorization.get()
        assert ex.requests == []


class TestConstruction:
    def test_no_credential_is_needed(self):
        Client(executor=Recording(ok()))

    def test_executor_with_transport_is_usage(self):
        with pytest.raises(UsageError):
            Client(executor=Recording(ok()), transport=httpx.MockTransport(lambda r: httpx.Response(200)))

    def test_async_executor_with_transport_is_usage(self):
        with pytest.raises(UsageError):
            AsyncClient(executor=AsyncRecording(ok()), transport=httpx.MockTransport(lambda r: httpx.Response(200)))

    def test_an_async_executor_on_the_sync_client_is_usage(self):
        with pytest.raises(UsageError):
            Client(executor=AsyncRecording(ok()))

    def test_a_sync_executor_on_the_async_client_is_usage(self):
        with pytest.raises(UsageError):
            AsyncClient(executor=Recording(ok()))

    def test_something_without_execute_is_usage(self):
        with pytest.raises(UsageError):
            Client(executor=object())

    def test_without_an_executor_a_credential_is_still_required(self):
        with pytest.raises(ValueError):
            Client()


class Recorder(BasecampHooks):
    def __init__(self):
        self.events = []

    def on_operation_start(self, info):
        self.events.append(("op_start", info.operation))

    def on_operation_end(self, info, result):
        self.events.append(("op_end", info.operation, type(result.error).__name__ if result.error else None))

    def on_request_start(self, info):
        self.events.append(("req_start", info.method, info.attempt))

    def on_request_end(self, info, result):
        self.events.append(("req_end", result.status_code))

    def on_retry(self, info, attempt, error, delay):
        self.events.append(("retry",))


class TestHooks:
    def test_request_hooks_fire_once_around_execute_with_attempt_one(self):
        hooks = Recorder()
        ex = Recording(ExecutorResponse(status=503))
        with pytest.raises(ApiError):
            Client(executor=ex, config=FAST, hooks=hooks).for_account("999").projects.get(project_id=1)
        assert hooks.events == [
            ("op_start", "get"),
            ("req_start", "GET", 1),
            ("req_end", 503),
            ("op_end", "get", "ApiError"),
        ]

    def test_a_raised_executor_error_ends_the_request_hook(self):
        hooks = Recorder()
        ex = Recording(ConnectionError("x"))
        with pytest.raises(ConnectionError):
            Client(executor=ex, config=FAST, hooks=hooks).for_account("999").projects.get(project_id=1)
        assert ("retry",) not in hooks.events
        assert hooks.events[1:3] == [("req_start", "GET", 1), ("req_end", None)]


class TestDownload:
    @respx.mock
    def test_hop_one_goes_through_the_executor_and_hop_two_does_not(self):
        signed = respx.get("https://signed.storage.example/doc.pdf?sig=1").mock(
            return_value=httpx.Response(200, content=b"PDF", headers={"Content-Type": "application/pdf"})
        )
        ex = Recording(
            ExecutorResponse(status=302, headers={"Location": "https://signed.storage.example/doc.pdf?sig=1"})
        )
        result = account(ex).download_url(f"{BASE}/999/blobs/abc/download/doc.pdf")
        assert result.body == b"PDF"
        assert len(ex.requests) == 1
        hop1 = ex.requests[0]
        assert dict(hop1.headers) == {"User-Agent": basecamp.client.HttpClient.USER_AGENT}
        assert hop1.operation_id == "DownloadURL"
        assert signed.called
        assert "authorization" not in {k.lower() for k in signed.calls[0].request.headers}

    def test_an_executor_that_followed_the_redirect_returns_the_file(self):
        ex = Recording(
            ExecutorResponse(status=200, headers={"Content-Type": "text/plain"}, body=b"hi", url="https://s.example/x")
        )
        result = account(ex).download_url(f"{BASE}/999/blobs/abc/download/x.txt")
        assert result.body == b"hi"
        assert len(ex.requests) == 1

    def test_a_hop_one_503_is_not_retried(self):
        ex = Recording(ExecutorResponse(status=503))
        with pytest.raises(ApiError):
            account(ex).download_url(f"{BASE}/999/blobs/abc/download/x.txt")
        assert len(ex.requests) == 1


# -- the default stack: cache_miss and streaming bodies ------------------------


class TestDefaultStackCacheMiss:
    def _client(self, handler):
        return Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))

    def test_an_ungoverned_504_is_retried(self):
        # The control: this path DOES retry a 504, so the next test's single
        # request is the only-if-cached rule, not an absent retry.
        calls = []
        client = self._client(lambda r: calls.append(r) or httpx.Response(504))
        with pytest.raises(ApiError):
            client.http.get("/999/projects.json")
        assert len(calls) == 3

    def test_an_only_if_cached_504_is_cache_miss_and_sent_once(self):
        calls = []
        client = self._client(lambda r: calls.append(r) or httpx.Response(504))
        with pytest.raises(CacheMissError) as info:
            client.http.get(
                "/999/projects.json", request_options=RequestOptions(headers={"Cache-Control": "only-if-cached"})
            )
        assert len(calls) == 1
        assert (info.value.http_status, info.value.retryable) == (504, False)

    def test_an_only_if_cached_504_on_the_download_set_is_not_retried(self):
        calls = []

        def handler(request):
            calls.append(request)
            return httpx.Response(504)

        client = self._client(handler)
        request = ExecutorRequest(
            method="GET",
            url=f"{BASE}/999/x",
            headers={"User-Agent": "u", "Cache-Control": "only-if-cached"},
            operation_id="DownloadURL",
            idempotent=True,
        )
        response = client.http.execute(request)
        assert response.status_code == 504
        assert len(calls) == 1


class TestDefaultExecutorDownloadHopRetrySet:
    """Hop 1 through the default executor retries SPEC section 14's set, not the GET set."""

    def _hop1(self, client):
        return client.http.execute(
            ExecutorRequest(
                method="GET",
                url=f"{BASE}/999/blobs/abc/download/x.txt",
                headers={"User-Agent": "u"},
                operation_id="DownloadURL",
                idempotent=True,
            )
        )

    def _client(self, answers, calls):
        def handler(request):
            calls.append(request)
            return answers.pop(0)

        return Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))

    def test_a_500_is_sent_once(self):
        calls = []
        assert self._hop1(self._client([httpx.Response(500)], calls)).status_code == 500
        assert len(calls) == 1

    def test_a_503_is_retried_and_the_302_comes_back(self):
        calls = []
        answers = [httpx.Response(503), httpx.Response(302, headers={"Location": "https://s.example/x"})]
        assert self._hop1(self._client(answers, calls)).status_code == 302
        assert len(calls) == 2

    def test_an_app_executor_sees_the_download_set(self):
        ex = Recording(ExecutorResponse(status=200, body=b"x"))
        account(ex).download_url(f"{BASE}/999/blobs/abc/download/x.txt")
        assert ex.requests[0].retry_policy.retry_on == frozenset({429, 502, 503, 504})


class TestDefaultExecutorHonoursTheWholePolicy:
    """SPEC section 13: the default executor honours the retry policy it is handed."""

    def _send(self, policy, client_cls=Client):
        calls = []
        client = client_cls(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(503)),
        )
        request = ExecutorRequest(
            method="GET",
            url=f"{BASE}/999/projects.json",
            headers={"User-Agent": "u"},
            operation_id="ListProjects",
            idempotent=True,
            retry_policy=policy,
        )
        return client, request, calls

    def test_a_capped_policy_sends_once(self):
        client, request, calls = self._send(RetryPolicy(max_attempts=1, retry_on=frozenset({503})))
        assert client.http.execute(request).status_code == 503
        assert len(calls) == 1

    def test_a_narrowed_set_sends_once(self):
        client, request, calls = self._send(RetryPolicy(max_attempts=3, retry_on=frozenset({429})))
        assert client.http.execute(request).status_code == 503
        assert len(calls) == 1

    def test_no_policy_gets_the_operations(self):
        client, request, calls = self._send(None)
        assert client.http.execute(request).status_code == 503
        assert len(calls) == FAST.max_retries

    def test_an_unwrapped_get_still_retries(self):
        calls = []
        client = Client(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(503)),
        )
        with pytest.raises(ApiError):
            client.for_account("999").projects.get(project_id=1)
        assert len(calls) == FAST.max_retries

    def test_a_wrappers_delay_and_backoff(self):
        slow = Config(base_url=BASE, max_retries=3, base_delay=3.0, max_jitter=0.0)
        calls = []
        client = Client(
            access_token="t",
            config=slow,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(503)),
        )
        _, request, _ = self._send(
            RetryPolicy(max_attempts=3, retry_on=frozenset({503}), base_delay_ms=1, backoff="constant")
        )
        started = time.monotonic()
        assert client.http.execute(request).status_code == 503
        assert len(calls) == 3
        assert time.monotonic() - started < 2.0

    @pytest.mark.asyncio
    async def test_async_a_capped_policy_sends_once(self):
        client, request, calls = self._send(RetryPolicy(max_attempts=1, retry_on=frozenset({503})), AsyncClient)
        assert (await client.http.execute(request)).status_code == 503
        assert len(calls) == 1


class TestDefaultExecutorHonoursIdempotent:
    """The default executor retries only what ``ExecutorRequest.idempotent`` allows."""

    def _request(self, idempotent):
        return ExecutorRequest(
            method="GET",
            url=f"{BASE}/999/projects.json",
            headers={"User-Agent": "u"},
            operation_id="ListProjects",
            idempotent=idempotent,
        )

    def test_a_get_marked_not_idempotent_is_sent_once(self):
        calls = []
        client = Client(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(503)),
        )
        assert client.http.execute(self._request(False)).status_code == 503
        assert len(calls) == 1

    def test_a_get_marked_idempotent_is_still_retried(self):
        calls = []
        client = Client(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(503)),
        )
        assert client.http.execute(self._request(True)).status_code == 503
        assert len(calls) > 1

    @pytest.mark.asyncio
    async def test_async_a_get_marked_not_idempotent_is_sent_once(self):
        calls = []
        client = AsyncClient(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(503)),
        )
        assert (await client.http.execute(self._request(False))).status_code == 503
        assert len(calls) == 1


class TestStreamingBodies:
    def test_a_stream_is_sent_with_its_length_and_reports_progress(self):
        seen = {}

        def handler(request):
            seen["headers"] = request.headers
            seen["body"] = request.read()
            return httpx.Response(200, json={"attachable_sgid": "s"})

        progress = []
        data = bytes(range(256)) * 1000
        body = RequestBody.from_stream(
            lambda: (data[i : i + 4096] for i in range(0, len(data), 4096)),
            content_type="application/octet-stream",
            length=len(data),
            on_progress=lambda sent, total: progress.append((sent, total)),
        )
        client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
        client.for_account("999").attachments.create(body=body, name="f.bin")
        assert seen["body"] == data
        assert seen["headers"]["content-length"] == str(len(data))
        assert "transfer-encoding" not in seen["headers"]
        assert seen["headers"]["content-type"] == "application/octet-stream"
        assert progress[-1] == (len(data), len(data))

    def test_the_401_replay_reopens_the_stream(self):
        bodies = []
        opened = []

        def handler(request):
            bodies.append(request.read())
            return httpx.Response(401) if len(bodies) == 1 else httpx.Response(200, json={"attachable_sgid": "s"})

        def factory():
            opened.append(1)
            return iter([b"abc", b"def"])

        provider = CountingProvider()
        client = Client(token_provider=provider, config=FAST, transport=httpx.MockTransport(handler))
        client.for_account("999").attachments.create(
            body=RequestBody.from_stream(factory, content_type="text/plain"), name="f"
        )
        assert provider.refreshes == 1
        assert bodies == [b"abcdef", b"abcdef"]
        assert len(opened) == 2

    def test_a_file_body(self, tmp_path):
        path = tmp_path / "f.bin"
        path.write_bytes(b"0123456789" * 10000)
        seen = {}

        def handler(request):
            seen["body"] = request.read()
            seen["length"] = request.headers.get("content-length")
            return httpx.Response(200, json={"id": 1})

        client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
        client.for_account("999").campfires.create_upload(
            campfire_id=1, body=RequestBody.from_file(path, content_type="application/zip"), name="f.bin"
        )
        assert seen["body"] == path.read_bytes()
        assert seen["length"] == "100000"

    def test_bytes_content_is_unchanged(self):
        seen = {}

        def handler(request):
            seen["body"] = request.read()
            seen["type"] = request.headers["content-type"]
            return httpx.Response(200, json={"id": 1})

        client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
        client.for_account("999").attachments.create(content=b"raw", content_type="image/png", name="a")
        assert seen == {"body": b"raw", "type": "image/png"}

    @pytest.mark.asyncio
    async def test_async_stream_from_an_async_generator(self):
        seen = {}

        async def handler(request):
            seen["body"] = await request.aread()
            return httpx.Response(200, json={"id": 1})

        async def chunks():
            for part in (b"one", b"two"):
                yield part

        progress = []
        client = AsyncClient(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
        await client.for_account("999").attachments.create(
            body=RequestBody.from_stream(
                chunks, content_type="text/plain", on_progress=lambda s, t: progress.append(s)
            ),
            name="a",
        )
        assert seen["body"] == b"onetwo"
        assert progress[-1] == 6

    def test_an_async_stream_on_the_sync_client_is_usage(self):
        async def chunks():
            yield b"x"

        client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(lambda r: httpx.Response(200)))
        with pytest.raises(UsageError):
            client.for_account("999").attachments.create(
                body=RequestBody.from_stream(chunks, content_type="text/plain"), name="a"
            )


# -- the async client ----------------------------------------------------------


class TestAsyncExecutor:
    @pytest.mark.asyncio
    async def test_a_503_is_executed_once(self):
        ex = AsyncRecording(ExecutorResponse(status=503))
        with pytest.raises(ApiError):
            await AsyncClient(executor=ex, config=FAST).for_account("999").projects.get(project_id=1)
        assert len(ex.requests) == 1

    @pytest.mark.asyncio
    async def test_a_401_with_a_refreshable_provider_is_answered_once(self):
        class AsyncProvider:
            refreshes = 0
            refreshable = True

            async def access_token(self):
                return "t"

            async def refresh(self):
                AsyncProvider.refreshes += 1
                return True

        ex = AsyncRecording(ExecutorResponse(status=401))
        with pytest.raises(AuthError):
            await (
                AsyncClient(executor=ex, config=FAST, token_provider=AsyncProvider())
                .for_account("999")
                .projects.get(project_id=1)
            )
        assert len(ex.requests) == 1
        assert AsyncProvider.refreshes == 0

    @pytest.mark.asyncio
    async def test_cancellation_propagates_unwrapped(self):
        started = asyncio.Event()

        class Hanging:
            async def execute(self, request):
                started.set()
                await asyncio.sleep(30)

        task = asyncio.ensure_future(
            AsyncClient(executor=Hanging(), config=FAST).for_account("999").projects.get(project_id=1)
        )
        await started.wait()
        task.cancel()
        with pytest.raises(asyncio.CancelledError):
            await task

    @pytest.mark.asyncio
    async def test_configure_is_refused(self):
        ex = AsyncRecording(ok())
        with pytest.raises(UsageError):
            await (
                AsyncClient(executor=ex, config=FAST)
                .for_account("999")
                .projects.get(project_id=1, request_options=RequestOptions(configure=lambda r: None))
            )
        assert ex.requests == []


# -- the executor conformance suite --------------------------------------------

LOOPBACK = Config(max_retries=1, base_delay=0.001, max_jitter=0.0)


class TestExecutorConformance:
    def test_the_default_executor_passes(self):
        report = run_executor_conformance(DefaultExecutor(access_token="t", config=LOOPBACK))
        assert report.passed, str(report)
        assert {c.name: c.status for c in report.cases} == {
            "sends-as-given": PASSED,
            "statuses-pass-through": PASSED,
            "non-idempotent-once": PASSED,
            "write-redirect-not-followed": PASSED,
            "cache-miss": PASSED,
            "revalidation": PASSED,
            "error-keeps-stored": PASSED,
            "redirected-read-whole": PASSED,
            "streaming-body": PASSED,
            "cancellation": NOT_APPLICABLE,
            "late-304": PASSED,
            "errors-pass-through": PASSED,
            "read-your-writes": PASSED,
            "fresh-after-store": PASSED,
        }
        assert tuple(c.name for c in report.cases) == CASES

    def test_an_executor_that_drops_fresh_after_fails_read_your_writes(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class DropsFreshAfter:
            def execute(self, request):
                response = inner.execute(request)
                headers = [(k, v) for k, v in response.headers if k.lower() != "fresh-after"]
                return ExecutorResponse(status=response.status, headers=headers, body=response.body)

        report = run_executor_conformance(DropsFreshAfter())
        assert report.case("read-your-writes").status == FAILED
        assert "Fresh-After" in (report.case("read-your-writes").detail)
        assert report.case("sends-as-given").status == PASSED

    def test_an_executor_that_stores_a_stale_answer_fails_read_your_writes(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class StoresEverything:
            def __init__(self):
                self.stored: dict[str, ExecutorResponse] = {}

            def execute(self, request):
                cache_control = next((v for k, v in request.headers.items() if k.lower() == "cache-control"), "")
                if request.method == "GET" and "only-if-cached" in cache_control:
                    if request.url in self.stored:
                        return self.stored[request.url]
                    raise ExecutorCacheMiss()
                response = inner.execute(request)
                if request.method == "GET" and 200 <= response.status < 300:
                    self.stored[request.url] = response
                return response

        report = run_executor_conformance(StoresEverything())
        assert report.case("read-your-writes").status == FAILED
        assert "stored a Freshness: stale answer" in (report.case("read-your-writes").detail)

    @pytest.mark.asyncio
    async def test_the_async_default_executor_passes(self):
        report = await run_executor_conformance_async(AsyncDefaultExecutor(access_token="t", config=LOOPBACK))
        assert report.passed, str(report)
        assert all(c.status == PASSED for c in report.cases), str(report)
        assert tuple(c.name for c in report.cases) == CASES

    def test_an_executor_that_retries_a_non_idempotent_503_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Retrying:
            def execute(self, request):
                response = inner.execute(request)
                for _ in range(2):
                    if response.status != 503:
                        break
                    response = inner.execute(request)
                return response

        report = run_executor_conformance(Retrying())
        assert not report.passed
        assert report.case("non-idempotent-once").status == FAILED
        assert report.case("sends-as-given").status == PASSED

    def test_an_executor_that_raises_on_a_post_503_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class RaisesOnPost503:
            def execute(self, request):
                response = inner.execute(request)
                if request.method == "POST" and response.status == 503:
                    raise ExecutorTimeout()
                return response

        report = run_executor_conformance(RaisesOnPost503())
        assert report.case("non-idempotent-once").status == FAILED
        assert report.case("statuses-pass-through").status == PASSED

    @pytest.mark.asyncio
    async def test_async_an_executor_that_raises_on_a_post_503_fails(self):
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)

        class RaisesOnPost503:
            async def execute(self, request):
                response = await inner.execute(request)
                if request.method == "POST" and response.status == 503:
                    raise ExecutorTimeout()
                return response

        report = await run_executor_conformance_async(RaisesOnPost503())
        assert report.case("non-idempotent-once").status == FAILED

    def _raw(self, double_user_agent=False, replace_user_agent=False):
        class Raw:
            """An executor on its own httpx client, as an app would write one."""

            def __init__(self):
                self.client = httpx.Client()

            def execute(self, request):
                headers = list(request.headers.items())
                if replace_user_agent:
                    # The app's own User-Agent with the SDK's token appended, as SPEC section 13 recommends.
                    sdk = request.headers["User-Agent"]
                    headers = [(k, v) for k, v in headers if k.lower() != "user-agent"]
                    headers.append(("User-Agent", f"MyApp/2.1 {sdk}"))
                if double_user_agent:
                    # An interceptor that APPENDS its own User-Agent rather than setting.
                    headers.append(("User-Agent", "app-interceptor/1.0"))
                content = request.body.read() if request.body is not None else None
                response = self.client.request(request.method, request.url, headers=headers, content=content)
                return ExecutorResponse(response.status_code, list(response.headers.multi_items()), response.content)

        return Raw()

    def test_an_executor_that_sets_the_headers_passes_sends_as_given(self):
        # The control for the next test: the same executor, setting not appending.
        report = run_executor_conformance(self._raw(double_user_agent=False))
        assert report.case("sends-as-given").status == PASSED, str(report)

    def test_a_pass_through_executor_that_sends_no_validators_passes_revalidation(self):
        report = run_executor_conformance(self._raw())
        assert report.case("revalidation").status == PASSED, str(report)

    def _etag_cache(self, resolve_304, flag=False):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class EtagCache:
            """Adds If-None-Match from its store; resolve_304 decides what a 304 becomes."""

            def __init__(self):
                self.stored = {}
                self.revalidated = 0

            def execute(self, request):
                stored = self.stored.get(request.url) if request.method == "GET" else None
                if stored is not None:
                    etag = dict((k.lower(), v) for k, v in stored.headers)["etag"]
                    request = ExecutorRequest(
                        **{**request.__dict__, "headers": {**request.headers, "If-None-Match": etag}}
                    )
                response = inner.execute(request)
                if response.status == 304 and stored is not None:
                    self.revalidated += 1
                    if not resolve_304:
                        return response
                    return dataclasses.replace(stored, not_modified=True) if flag else stored
                etagged = any(k.lower() == "etag" for k, _ in response.headers)
                if request.method == "GET" and response.status == 200 and etagged:
                    # Freshness and Fresh-After describe one exchange: never stored.
                    self.stored[request.url] = _without_claims(response)
                return response

        return EtagCache()

    def test_a_caching_executor_that_resolves_its_304_passes_revalidation(self):
        executor = self._etag_cache(resolve_304=True)
        report = run_executor_conformance(executor)
        assert report.case("revalidation").status == PASSED, str(report)
        assert executor.revalidated >= 1  # the 304 really happened

    def test_a_caching_executor_that_hands_back_the_raw_304_fails_revalidation(self):
        report = run_executor_conformance(self._etag_cache(resolve_304=False))
        case = report.case("revalidation")
        assert case.status == FAILED
        assert "api_error" in case.detail and "304" in case.detail
        # 304 is still api_error in statuses-pass-through.
        assert report.case("statuses-pass-through").status == PASSED

    def test_an_executor_that_replaces_the_user_agent_passes(self):
        report = run_executor_conformance(self._raw(replace_user_agent=True))
        assert report.case("sends-as-given").status == PASSED, str(report)

    def test_an_executor_that_changes_accept_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Rewriting:
            def execute(self, request):
                headers = {**request.headers, "Accept": "*/*"}
                return inner.execute(ExecutorRequest(**{**request.__dict__, "headers": headers}))

        assert run_executor_conformance(Rewriting()).case("sends-as-given").status == FAILED

    def test_an_executor_that_appends_a_second_user_agent_fails(self):
        report = run_executor_conformance(self._raw(double_user_agent=True))
        case = report.case("sends-as-given")
        assert case.status == FAILED
        assert "user-agent arrived 2 times" in case.detail

    def test_an_executor_that_throws_on_404_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Throwing:
            def execute(self, request):
                response = inner.execute(request)
                if response.status == 404:
                    raise RuntimeError("not found")
                return response

        report = run_executor_conformance(Throwing())
        assert report.case("statuses-pass-through").status == FAILED

    def test_an_executor_that_drops_a_caller_header_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Dropping:
            def execute(self, request):
                headers = {k: v for k, v in request.headers.items() if not k.lower().startswith("x-")}
                return inner.execute(ExecutorRequest(**{**request.__dict__, "headers": headers}))

        report = run_executor_conformance(Dropping())
        assert report.case("sends-as-given").status == FAILED

    def test_an_executor_that_buffers_a_stream_without_progress_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class NoProgress:
            supports_upload_progress = True  # declared, and not done

            def execute(self, request):
                if request.body is not None and request.body.kind == "stream":
                    data = request.body.read()
                    request = ExecutorRequest(**{**request.__dict__, "body": RequestBody.from_bytes(data)})
                return inner.execute(request)

        report = run_executor_conformance(NoProgress())
        assert report.case("streaming-body").status == FAILED

    def test_an_executor_that_does_not_declare_progress_owes_only_the_bytes(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Buffering:
            def execute(self, request):
                if request.body is not None and request.body.kind == "stream":
                    data = request.body.read()
                    request = ExecutorRequest(**{**request.__dict__, "body": RequestBody.from_bytes(data)})
                return inner.execute(request)

        report = run_executor_conformance(Buffering())
        assert report.case("streaming-body").status == PASSED, str(report)
        assert Client(executor=Buffering()).supports_upload_progress is False

    def test_an_executor_that_corrupts_a_stream_fails_whatever_it_declares(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Truncating:
            def execute(self, request):
                if request.body is not None and request.body.kind == "stream":
                    data = request.body.read()[:-1]
                    request = ExecutorRequest(**{**request.__dict__, "body": RequestBody.from_bytes(data)})
                return inner.execute(request)

        assert run_executor_conformance(Truncating()).case("streaming-body").status == FAILED

    def test_upload_progress_capability(self):
        assert DefaultExecutor.supports_upload_progress is True
        assert AsyncDefaultExecutor.supports_upload_progress is True
        assert Client(access_token="t").supports_upload_progress is True
        assert Client(executor=DefaultExecutor(access_token="t")).supports_upload_progress is True
        assert AsyncClient(executor=AsyncRecording(ok())).supports_upload_progress is False

    @pytest.mark.asyncio
    async def test_an_async_executor_that_swallows_cancellation_fails(self):
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)

        class Swallowing:
            async def execute(self, request):
                try:
                    return await inner.execute(request)
                except asyncio.CancelledError:
                    raise ConnectionError("cancelled") from None

        report = await run_executor_conformance_async(Swallowing())
        assert report.case("cancellation").status == FAILED

    def test_an_executor_that_sends_a_cache_only_read_without_the_directive_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)
        report = run_executor_conformance(_SendsCacheOnlyPlain(inner, lambda request: True))
        assert [c.name for c in report.cases if c.status == FAILED] == ["cache-miss"], str(report)
        assert report.case("cache-miss").detail.endswith("reached the server without only-if-cached"), str(report)
        assert report.case("cache-miss").detail.startswith("/cache/"), str(report)

    def test_a_client_cache_only_read_sent_without_the_directive_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)
        clients_only = _SendsCacheOnlyPlain(inner, lambda request: request.operation_id is not None)
        report = run_executor_conformance(clients_only)
        assert [c.name for c in report.cases if c.status == FAILED] == ["cache-miss"], str(report)
        assert report.case("cache-miss").detail == f"client: {_CACHE_PATH} reached the server without only-if-cached"

    def test_an_executor_that_answers_a_miss_from_its_store_without_sending_passes(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class StoreOnly:
            def execute(self, request):
                if "only-if-cached" in (request.headers.get("Cache-Control") or ""):
                    raise ExecutorCacheMiss()
                return inner.execute(request)

        assert run_executor_conformance(StoreOnly()).case("cache-miss").status == PASSED

    def test_an_executor_that_uploads_a_stream_twice_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Twice:
            def execute(self, request):
                first = inner.execute(request)
                if request.body is not None and request.body.kind == "stream":
                    inner.execute(request)
                return first

        report = run_executor_conformance(Twice())
        assert [c.name for c in report.cases if c.status == FAILED] == ["streaming-body"], str(report)
        assert report.case("streaming-body").detail == "the upload reached the server 2 times, not once"

    @pytest.mark.asyncio
    async def test_an_async_executor_that_leaves_a_cancelled_send_running_fails(self):
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)
        sends: list[asyncio.Future] = []

        class Detaching:
            # Surfaces the caller's cancellation at once, while the send runs on
            # behind a shield the cancellation never reaches.
            async def execute(self, request):
                send = asyncio.ensure_future(inner.execute(request))
                sends.append(send)
                return await asyncio.shield(send)

        report = await run_executor_conformance_async(Detaching())
        assert [c.name for c in report.cases if c.status == FAILED] == ["cancellation"], str(report)
        assert report.case("cancellation").detail == "cancelling the call left the request open at the server"
        # The suite released the held reply after its verdict, so the detached send finished.
        await asyncio.wait_for(asyncio.gather(*sends, return_exceptions=True), 10)

    @pytest.mark.asyncio
    async def test_an_async_executor_that_cancels_one_of_two_held_sends_fails(self):
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)
        hedges: list[asyncio.Future] = []

        class Hedging:
            # Sends the held read twice at once. Cancelled, it ends the send it
            # awaits 500 ms late, so both have reached the server, and leaves
            # the other running.
            async def execute(self, request):
                if not request.url.split("?", 1)[0].endswith(f"/projects/{_HOLD_PROJECT}.json"):
                    return await inner.execute(request)
                hedges.append(asyncio.ensure_future(inner.execute(request)))
                send = asyncio.ensure_future(inner.execute(request))
                try:
                    return await asyncio.shield(send)
                except asyncio.CancelledError:
                    await asyncio.sleep(0.5)
                    send.cancel()
                    with contextlib.suppress(BaseException):
                        await send
                    raise

        report = await run_executor_conformance_async(Hedging())
        assert [c.name for c in report.cases if c.status == FAILED] == ["cancellation"], str(report)
        assert report.case("cancellation").detail == "cancelling the call left the request open at the server"
        await asyncio.wait_for(asyncio.gather(*hedges, return_exceptions=True), 10)


# -- write-redirect-not-followed, error-keeps-stored, redirected-read-whole ------


def _cases_detail(report, name):
    """The case's failures, each in full: the report joins them with "; "."""
    return report.case(name).detail


class TestWriteRedirectsAndStoredAnswers:
    def test_an_executor_that_follows_a_writes_redirect_fails_write_redirect_not_followed(self):
        report = run_executor_conformance(_FollowsRedirects(DefaultExecutor(access_token="t", config=LOOPBACK)))
        case = report.case("write-redirect-not-followed")
        assert case.status == FAILED, str(report)
        detail = _cases_detail(report, "write-redirect-not-followed")
        assert "PUT answered 302 was followed: 1 request(s) reached its Location" in detail, str(report)
        assert "POST answered 307 was followed: 1 request(s) reached its Location" in detail, str(report)
        assert "client: the update's 302 was followed: 1 request(s) reached its Location" in detail, str(report)

    @pytest.mark.asyncio
    async def test_async_an_executor_that_follows_a_writes_redirect_fails_write_redirect_not_followed(self):
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)
        report = await run_executor_conformance_async(_AsyncFollowsRedirects(inner))
        detail = _cases_detail(report, "write-redirect-not-followed")
        assert "PUT answered 302 was followed: 1 request(s) reached its Location" in detail, str(report)
        assert "POST answered 307 was followed: 1 request(s) reached its Location" in detail, str(report)
        assert "client: the update's 302 was followed: 1 request(s) reached its Location" in detail, str(report)

    def test_an_executor_that_raises_the_sdks_api_error_for_a_writes_redirect_passes(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class RaisesOnWriteRedirect:
            def execute(self, request):
                response = inner.execute(request)
                if request.method != "GET" and 300 <= response.status <= 399:
                    raise ApiError("redirected", http_status=response.status)
                return response

        report = run_executor_conformance(RaisesOnWriteRedirect())
        assert report.case("write-redirect-not-followed").status == PASSED, str(report)

    def test_an_executor_that_raises_another_error_for_a_writes_redirect_fails(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class RaisesOnWriteRedirect:
            def execute(self, request):
                response = inner.execute(request)
                if request.operation_id is None and request.method != "GET" and 300 <= response.status <= 399:
                    raise ApiError("redirected", http_status=500)
                return response

        detail = run_executor_conformance(RaisesOnWriteRedirect()).case("write-redirect-not-followed").detail
        assert "PUT answered 302: executor raised" in detail
        assert "POST answered 307: executor raised" in detail

    def test_a_storing_executor_passes_from_its_store(self):
        executor = _Storing("keeps_what_the_origin_sent")
        report = run_executor_conformance(executor)
        assert report.case("write-redirect-not-followed").status == PASSED, str(report)
        assert report.case("error-keeps-stored").status == PASSED, str(report)
        assert report.case("redirected-read-whole").status == PASSED, str(report)
        assert executor.store_answers(_STORED_PATH) == 3, "the cache-only reads came from the store"
        assert executor.store_answers(_DOWNLOAD_PATH) == 2, "reads 2 and 3 were the stored 302"

    @pytest.mark.asyncio
    async def test_async_a_storing_executor_passes_from_its_store(self):
        executor = _AsyncStoring("keeps_what_the_origin_sent")
        report = await run_executor_conformance_async(executor)
        assert report.case("write-redirect-not-followed").status == PASSED, str(report)
        assert report.case("error-keeps-stored").status == PASSED, str(report)
        assert report.case("redirected-read-whole").status == PASSED, str(report)
        assert executor.store_answers(_STORED_PATH) == 3, "the cache-only reads came from the store"
        assert executor.store_answers(_DOWNLOAD_PATH) == 2, "reads 2 and 3 were the stored 302"

    def test_an_executor_that_stores_a_5xx_fails_error_keeps_stored(self):
        report = run_executor_conformance(_Storing("stores_every_status"))
        assert _cases_detail(report, "error-keeps-stored") == "; ".join(
            [
                "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy",
                "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
            ]
        ), str(report)

    def test_an_executor_that_drops_its_entry_on_a_5xx_fails_error_keeps_stored(self):
        report = run_executor_conformance(_Storing("drops_on_error"))
        assert _cases_detail(report, "error-keeps-stored") == "; ".join(
            [
                "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
                "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
            ]
        ), str(report)

    @pytest.mark.asyncio
    async def test_async_an_executor_that_drops_its_entry_on_a_5xx_fails_error_keeps_stored(self):
        report = await run_executor_conformance_async(_AsyncStoring("drops_on_error"))
        assert _cases_detail(report, "error-keeps-stored") == "; ".join(
            [
                "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
                "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
            ]
        ), str(report)

    # A read-retry policy's waits cost time, not correctness: through one the
    # suite judges what the bare executor gets, and the policy's resends of
    # error-keeps-stored's two 5xx reads really happen (1 first read, then 4
    # attempts for each of the 503 and the 500).

    def _passes_what_the_bare_double_passes(self, bare, retried):
        # Every case comes out as it did bare, statuses-pass-through and
        # non-idempotent-once included: their client reads of an idempotent
        # 5xx pay a retry sequence too.
        assert bare.case("error-keeps-stored").status == PASSED, str(bare)
        assert {c.name: c.status for c in retried.cases} == {c.name: c.status for c in bare.cases}, str(retried)

    def _retried_both_5xx_reads(self, executor, started):
        assert executor.inner.store_answers(_STORED_PATH) == 3, "the cache-only reads came from the store"
        assert executor.attempts[_STORED_PATH] >= 9, executor.attempts
        assert executor.resends[_STORED_PATH] == 2 * len(_RETRY_WAITS_S), executor.resends
        assert time.monotonic() - started >= 2 * sum(_RETRY_WAITS_S), "the resends waited"

    def test_a_slow_retrying_storing_executor_passes_what_the_storing_one_does(self):
        bare = run_executor_conformance(_Storing("keeps_what_the_origin_sent"))
        executor = _SlowRetrying(_Storing("keeps_what_the_origin_sent"))
        started = time.monotonic()
        report = run_executor_conformance(executor)
        self._passes_what_the_bare_double_passes(bare, report)
        self._retried_both_5xx_reads(executor, started)

    @pytest.mark.asyncio
    async def test_async_a_slow_retrying_storing_executor_passes_what_the_storing_one_does(self):
        bare = await run_executor_conformance_async(_AsyncStoring("keeps_what_the_origin_sent"))
        executor = _AsyncSlowRetrying(_AsyncStoring("keeps_what_the_origin_sent"))
        started = time.monotonic()
        report = await run_executor_conformance_async(executor)
        self._passes_what_the_bare_double_passes(bare, report)
        self._retried_both_5xx_reads(executor, started)

    def test_a_slow_retrying_executor_that_stores_a_5xx_still_fails_error_keeps_stored(self):
        bare = run_executor_conformance(_Storing("stores_every_status"))
        executor = _SlowRetrying(_Storing("stores_every_status"))
        report = run_executor_conformance(executor)
        assert report.case("error-keeps-stored").status == FAILED, str(report)
        assert _cases_detail(report, "error-keeps-stored") == _cases_detail(bare, "error-keeps-stored"), str(report)
        # Its stored 5xx answers the cache-only reads too, and those it resends as well.
        assert executor.resends[_STORED_PATH] >= 2 * len(_RETRY_WAITS_S), executor.resends

    def test_a_slow_retrying_executor_that_drops_its_entry_on_a_5xx_still_fails_error_keeps_stored(self):
        bare = run_executor_conformance(_Storing("drops_on_error"))
        executor = _SlowRetrying(_Storing("drops_on_error"))
        report = run_executor_conformance(executor)
        assert report.case("error-keeps-stored").status == FAILED, str(report)
        assert _cases_detail(report, "error-keeps-stored") == _cases_detail(bare, "error-keeps-stored"), str(report)
        assert executor.resends[_STORED_PATH] == 2 * len(_RETRY_WAITS_S), executor.resends

    def test_a_stored_body_handed_back_as_a_memoryview_passes_error_keeps_stored(self):
        # The SDK reads any buffer as its bytes, so the case judges those.
        inner = _Storing("keeps_what_the_origin_sent")

        class AsMemoryview:
            def execute(self, request):
                response = inner.execute(request)
                return dataclasses.replace(response, body=memoryview(bytes(response.body)))

        report = run_executor_conformance(AsMemoryview())
        assert report.case("error-keeps-stored").status == PASSED, str(report)
        assert inner.store_answers(_STORED_PATH) == 3, "the cache-only reads came from the store"

    def test_an_executor_that_serves_a_rewritten_stored_body_fails_error_keeps_stored(self):
        # The stored project, same name and fields, re-encoded: a hit must be
        # the body the server sent, byte for byte.
        inner = _Storing("keeps_what_the_origin_sent")

        class Reencodes:
            def execute(self, request):
                response = inner.execute(request)
                if "only-if-cached" not in (request.headers.get("Cache-Control") or ""):
                    return response
                body = json.dumps(json.loads(response.body), separators=(",", ":")).encode()
                return dataclasses.replace(response, body=body)

        report = run_executor_conformance(Reencodes())
        stored = "came back as Stored in a body other than the one the server sent"
        assert _cases_detail(report, "error-keeps-stored") == "; ".join(
            [
                f"the cache-only read after the first read {stored}",
                f"503: the cache-only read after it {stored}, not the stored copy",
                f"500: the cache-only read after it {stored}, not the stored copy",
            ]
        ), str(report)

    @pytest.mark.asyncio
    async def test_async_a_slow_retrying_executor_that_drops_its_entry_on_a_5xx_still_fails_error_keeps_stored(self):
        bare = await run_executor_conformance_async(_AsyncStoring("drops_on_error"))
        executor = _AsyncSlowRetrying(_AsyncStoring("drops_on_error"))
        report = await run_executor_conformance_async(executor)
        assert report.case("error-keeps-stored").status == FAILED, str(report)
        assert _cases_detail(report, "error-keeps-stored") == _cases_detail(bare, "error-keeps-stored"), str(report)
        assert executor.resends[_STORED_PATH] == 2 * len(_RETRY_WAITS_S), executor.resends

    @pytest.mark.parametrize(
        "status, location",
        [
            (302, "/elsewhere/download/file?sig=conformance"),
            (307, "/download/file?sig=conformance"),
            (302, "http://other.invalid/download/file?sig=conformance"),
            (302, "/download/file"),
        ],
    )
    def test_an_executor_that_rewrites_hop_1s_redirect_fails_redirected_read_whole(self, status, location):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class Rewriting:
            def execute(self, request):
                response = inner.execute(request)
                if request.operation_id == "DownloadURL":
                    return ExecutorResponse(status, [("Location", location)], b"")
                return response

        detail = run_executor_conformance(Rewriting()).case("redirected-read-whole").detail
        assert detail == "; ".join(
            f"read {read}: returned {status} with Location {location}, not the redirect the server sent"
            for read in (1, 2, 3)
        )

    def test_an_executor_that_adds_userinfo_to_hop_1s_redirect_fails_redirected_read_whole(self):
        class AddsUserinfo:
            def execute(self, request):
                location = request.url.replace("://", "://user@", 1).replace("/download/hop1", "/download/file")
                return ExecutorResponse(302, [("Location", f"{location}?sig=conformance")], b"")

        executor = AddsUserinfo()
        detail = run_executor_conformance(executor).case("redirected-read-whole").detail
        assert detail.count("not the redirect the server sent") == 3, detail
        assert "://user@" in detail

    def test_a_redirect_with_no_body_is_read_as_empty(self):
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class NoBody:
            def execute(self, request):
                response = inner.execute(request)
                if 300 <= response.status <= 399:
                    return ExecutorResponse(response.status, response.headers, None)  # type: ignore[arg-type]
                return response

        report = run_executor_conformance(NoBody())
        assert report.case("write-redirect-not-followed").status == PASSED, str(report)
        assert report.case("redirected-read-whole").status == PASSED, str(report)

    def test_the_hop_1_probe_is_the_request_the_sdks_download_hands_the_executor(self):
        base = "http://127.0.0.1:1"
        recorder = Recording(ExecutorResponse(302, [("Location", "/download/file?sig=conformance")], b""))
        Client(executor=recorder, config=_conformance._config(base))._http.get_download(f"{base}{_DOWNLOAD_PATH}")
        sdk, probe = recorder.requests[0], _conformance._download_request(base)
        # Every field but the User-Agent's value, which is the suite's own.
        # RequestOptions compares by identity, so both must be empty, then one stands in for both.
        for request in (sdk, probe):
            options = request.request_options
            assert not options.headers and not options.values and options.configure is None
        same = RequestOptions()
        assert dataclasses.replace(
            sdk, headers={**sdk.headers, "User-Agent": "ua"}, request_options=same
        ) == dataclasses.replace(probe, headers={**probe.headers, "User-Agent": "ua"}, request_options=same)
        assert set(sdk.headers) == {"User-Agent"}
        assert probe.retry_policy is not None and probe.retry_policy.retry_on == frozenset({429, 502, 503, 504})

    def test_an_executor_that_keeps_a_redirect_as_an_empty_200_fails_redirected_read_whole(self):
        report = run_executor_conformance(_Storing("keeps_redirects_as_200"))
        assert _cases_detail(report, "redirected-read-whole") == "; ".join(
            [
                "read 2: returned 200 with 0 bytes that are not the file; "
                "a redirect's empty body kept as a 200 is handed to the caller as the file",
                "read 3: returned 200 with 0 bytes that are not the file; "
                "a redirect's empty body kept as a 200 is handed to the caller as the file",
            ]
        ), str(report)


# -- fresh-after-store ----------------------------------------------------------

_FAS = "keeps_what_the_origin_sent"


def _failed(report):
    return [c.name for c in report.cases if c.status == FAILED]


class TestFreshAfterStore:
    def test_runs_after_read_your_writes_before_late_304(self):
        assert CASES.index("fresh-after-store") == CASES.index("read-your-writes") + 1
        assert CASES.index("late-304") == CASES.index("fresh-after-store") + 1

    def test_the_default_executor_passes_it_stores_nothing(self):
        report = run_executor_conformance(DefaultExecutor(access_token="t", config=LOOPBACK))
        assert report.case("fresh-after-store").status == PASSED, str(report)

    @pytest.mark.asyncio
    async def test_the_async_default_executor_passes_it_stores_nothing(self):
        report = await run_executor_conformance_async(AsyncDefaultExecutor(access_token="t", config=LOOPBACK))
        assert report.case("fresh-after-store").status == PASSED, str(report)

    def test_a_conforming_validating_store_passes_every_case(self):
        executor = _Storing(_FAS, validates=True)
        report = run_executor_conformance(executor)
        assert _failed(report) == [], str(report)
        # It stored, and revalidated steps 2, 4 and 6: the case judged a store.
        assert executor.store_answers(_FAS_PATH) == 2, "steps 3 and 5 came from the store"
        assert executor.revalidated.count(_FAS_PATH) == 2, "steps 2 and 6 were 304s"

    @pytest.mark.asyncio
    async def test_async_a_conforming_validating_store_passes_every_case(self):
        executor = _AsyncStoring(_FAS, validates=True)
        report = await run_executor_conformance_async(executor)
        assert _failed(report) == [], str(report)
        assert executor.store_answers(_FAS_PATH) == 2
        assert executor.revalidated.count(_FAS_PATH) == 2

    def test_a_conforming_store_that_sends_no_validators_passes_every_case(self):
        executor = _Storing(_FAS)
        report = run_executor_conformance(executor)
        assert _failed(report) == [], str(report)
        assert executor.store_answers(_FAS_PATH) == 2

    def test_a_store_that_steps_aside_for_fresh_after_fails(self):
        # bc3-ios: an allowlisting store sends a tokened GET with no
        # validators and stores nothing, so the store keeps version 1.
        report = run_executor_conformance(_Storing(_FAS, validates=True, steps_aside_for_fresh_after=True))
        assert _failed(report) == ["fresh-after-store"], str(report)
        detail = report.case("fresh-after-store").detail
        assert "step 4, a GET carrying Fresh-After, reached the server without If-None-Match" in detail
        assert "step 5, a cache-only GET after step 4's 200, answered version 1, not version 2" in detail

    @pytest.mark.asyncio
    async def test_async_a_store_that_steps_aside_for_fresh_after_fails(self):
        report = await run_executor_conformance_async(
            _AsyncStoring(_FAS, validates=True, steps_aside_for_fresh_after=True)
        )
        assert _failed(report) == ["fresh-after-store"], str(report)
        assert "answered version 1, not version 2" in report.case("fresh-after-store").detail

    def test_a_store_that_keeps_freshness_claims_fails(self):
        report = run_executor_conformance(_Storing(_FAS, validates=True, keeps_freshness_claims=True))
        assert _failed(report) == ["fresh-after-store"], str(report)
        assert report.case("fresh-after-store").detail == (
            "step 5, a cache-only GET, answered with a stored Freshness and Fresh-After; "
            "step 6, answered by a bare 304, came back carrying Freshness and Fresh-After the 304 did not have"
        )

    def test_a_store_that_answers_fresh_after_from_a_fresh_entry_fails(self):
        report = run_executor_conformance(_Storing(_FAS, answers_fresh_after_from_store=True))
        assert _failed(report) == ["fresh-after-store"], str(report)
        assert report.case("fresh-after-store").detail.startswith(
            "step 4, a GET carrying Fresh-After, never reached the server: it was answered from the store"
        )

    def test_a_store_that_strips_the_claims_from_the_answer_it_returns_fails(self):
        report = run_executor_conformance(_Storing(_FAS, validates=True, strips_claims_from_answer=True))
        assert _failed(report) == ["fresh-after-store"], str(report)
        assert report.case("fresh-after-store").detail == (
            "step 4, answered 200 with Freshness: fresh and a Fresh-After token, came back without "
            "Freshness and Fresh-After as the server sent it"
        )

    @pytest.mark.asyncio
    async def test_async_a_store_that_strips_the_claims_from_the_answer_it_returns_fails(self):
        report = await run_executor_conformance_async(
            _AsyncStoring(_FAS, validates=True, strips_claims_from_answer=True)
        )
        assert _failed(report) == ["fresh-after-store"], str(report)
        assert "came back without Freshness and Fresh-After" in report.case("fresh-after-store").detail

    def test_an_etag_cache_that_answers_a_304_with_a_stored_claim_fails(self):
        # No cache-only reads of its own (they miss at the origin), but its
        # 304 answer replays the stored 200's Freshness and Fresh-After.
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class WholeHeaders:
            def __init__(self):
                self.stored = {}

            def execute(self, request):
                stored = self.stored.get(request.url) if request.method == "GET" else None
                if stored is not None and not _carries_only_if_cached(request):
                    headers = {**request.headers, "If-None-Match": _etag(stored)}
                    request = dataclasses.replace(request, headers=headers)
                response = inner.execute(request)
                if response.status == 304 and stored is not None:
                    return stored
                if request.method == "GET" and response.status == 200 and _etag(response):
                    self.stored[request.url] = response
                return response

        report = run_executor_conformance(WholeHeaders())
        assert _failed(report) == ["fresh-after-store"], str(report)
        assert report.case("fresh-after-store").detail == (
            "step 6, answered by a bare 304, came back carrying Freshness and Fresh-After the 304 did not have"
        )


def _carries_only_if_cached(request):
    return any(k.lower() == "cache-control" and "only-if-cached" in v.lower() for k, v in request.headers.items())


# -- late-304 -------------------------------------------------------------------

_LATE_FAILURE = (
    "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2"
)


class TestLate304:
    def test_runs_after_cancellation_before_errors_pass_through(self):
        assert CASES[-5:] == (
            "cancellation",
            "read-your-writes",
            "fresh-after-store",
            "late-304",
            "errors-pass-through",
        )

    def test_a_store_that_refreshes_only_the_entry_its_304_validated_passes(self):
        executor = _Storing("keeps_what_the_origin_sent", validates=True)
        report = run_executor_conformance(executor)
        assert report.case("late-304").status == PASSED, str(report)
        # The late 304 really came back: read A's, the case's only one.
        assert executor.revalidated.count(_LATE_PATH) == 1
        assert executor.late_304s.count(_LATE_PATH) == 1  # after B stored version 2

    @pytest.mark.asyncio
    async def test_async_a_store_that_refreshes_only_the_entry_its_304_validated_passes(self):
        executor = _AsyncStoring("keeps_what_the_origin_sent", validates=True)
        report = await run_executor_conformance_async(executor)
        assert report.case("late-304").status == PASSED, str(report)
        assert executor.revalidated.count(_LATE_PATH) == 1
        assert executor.late_304s.count(_LATE_PATH) == 1  # after B stored version 2

    def test_a_store_that_writes_a_late_304s_refresh_back_over_the_newer_entry_fails(self):
        executor = _Storing("keeps_what_the_origin_sent", validates=True, late_304_unconditional=True)
        report = run_executor_conformance(executor)
        assert report.case("late-304").status == FAILED, str(report)
        assert _cases_detail(report, "late-304") == _LATE_FAILURE
        assert executor.revalidated.count(_LATE_PATH) == 1
        assert executor.late_304s.count(_LATE_PATH) == 1  # after B stored version 2

    @pytest.mark.asyncio
    async def test_async_a_store_that_writes_a_late_304s_refresh_back_over_the_newer_entry_fails(self):
        executor = _AsyncStoring("keeps_what_the_origin_sent", validates=True, late_304_unconditional=True)
        report = await run_executor_conformance_async(executor)
        assert _cases_detail(report, "late-304") == _LATE_FAILURE
        assert executor.revalidated.count(_LATE_PATH) == 1
        assert executor.late_304s.count(_LATE_PATH) == 1  # after B stored version 2

    def test_a_store_that_sends_no_validators_passes_no_304_comes_back_late(self):
        executor = _Storing("keeps_what_the_origin_sent", late_304_unconditional=True)
        report = run_executor_conformance(executor)
        assert report.case("late-304").status == PASSED, str(report)
        assert executor.revalidated.count(_LATE_PATH) == 0
        # Read A went to the origin carrying no validator, and was answered 200 at once.

    def test_an_executor_that_sends_one_request_at_a_time_passes(self):
        # B can't reach the server while A is held, so no newer entry lands
        # first: the case waits out its bound, releases A and passes, even
        # over a store that would otherwise fail it.
        # Its read timeout outlasts the case's 5 s bound on B, so A is still
        # waiting when the case releases it.
        client = httpx.Client(follow_redirects=False, timeout=30)
        inner = _Storing("keeps_what_the_origin_sent", client, validates=True, late_304_unconditional=True)
        report = run_executor_conformance(_OneAtATime(inner))
        assert report.case("late-304").status == PASSED, str(report)
        # A was released after the bound, before B stored anything: its 304 wasn't late.
        assert inner.revalidated.count(_LATE_PATH) == 1
        assert inner.late_304s.count(_LATE_PATH) == 0

    def test_an_executor_whose_held_read_times_out_before_the_release_passes(self):
        # A gives up (1 s read timeout) while B waits behind it; B then stores
        # version 2 before the release, but no 304 ever reaches A.
        client = httpx.Client(follow_redirects=False, timeout=1)
        inner = _Storing("keeps_what_the_origin_sent", client, validates=True, late_304_unconditional=True)
        report = run_executor_conformance(_OneAtATime(inner))
        assert report.case("late-304").status == PASSED, str(report)
        assert inner.revalidated.count(_LATE_PATH) == 0

    @pytest.mark.asyncio
    async def test_async_a_store_that_sends_no_validators_passes_no_304_comes_back_late(self):
        executor = _AsyncStoring("keeps_what_the_origin_sent", late_304_unconditional=True)
        report = await run_executor_conformance_async(executor)
        assert report.case("late-304").status == PASSED, str(report)
        assert executor.revalidated.count(_LATE_PATH) == 0

    def test_the_default_executor_passes_it_stores_nothing(self):
        # Its stack keeps no ETag cache: the first cache-only read misses and
        # the case ends there.
        report = run_executor_conformance(DefaultExecutor(access_token="t", config=LOOPBACK))
        assert report.case("late-304").status == PASSED, str(report)


class _FollowsRedirects:
    """Follows every redirect its inner executor returns, writes included, with
    the same method, headers and body: what an app's HTTP client configured to
    follow every hop (httpx's follow_redirects=True on a 307) does to a write."""

    def __init__(self, inner):
        self.inner = inner

    def _next(self, request, response):
        location = dict((k.lower(), v) for k, v in _pairs(response.headers)).get("location")
        if not 300 <= response.status <= 399 or not location:
            return None
        return dataclasses.replace(request, url=str(httpx.URL(request.url).join(location)))

    def execute(self, request):
        response = self.inner.execute(request)
        for _ in range(5):
            following = self._next(request, response)
            if following is None:
                break
            request = following
            response = self.inner.execute(request)
        return response


class _AsyncFollowsRedirects(_FollowsRedirects):
    async def execute(self, request):  # type: ignore[override]
        response = await self.inner.execute(request)
        for _ in range(5):
            following = self._next(request, response)
            if following is None:
                break
            request = following
            response = await self.inner.execute(request)
        return response


def _pairs(headers):
    return list(headers.items()) if hasattr(headers, "items") else list(headers)


class _Storing:
    """An app executor with a store of its own, keyed by URL, over an httpx
    client that follows no redirect. A GET carrying only-if-cached (cacheOnly)
    is answered from the store or misses; one carrying no-cache (networkOnly)
    or Fresh-After goes to the origin; any other is answered from the store
    when it holds the URL. It never stores Freshness or Fresh-After, nor a 2xx
    marked no-store (SPEC section 13 "Reads that carry Fresh-After",
    "Read-Your-Writes Tokens"). What it stores is its mode's:

    - keeps_what_the_origin_sent: a 2xx or 3xx as it came; a 5xx leaves the entry.
    - stores_every_status (wrong): whatever came back, a 5xx included.
    - drops_on_error (wrong): removes the entry on any status but a 2xx or 3xx.
    - keeps_redirects_as_200 (wrong): a 3xx as a 200 with the 3xx's (empty) body.

    With `validates`, a default-policy or network-only GET of a URL whose
    entry carries an ETag goes to the origin with If-None-Match, and a 304 answers from the
    entry it validated, refreshing it only while that entry is still the one
    stored (SPEC section 17 step 2); `late_304_unconditional` (wrong) refreshes
    it regardless, writing an older entry back over a newer one. Each 304 is
    counted in `revalidated`, by path, and in `late_304s` too when it arrived
    once the entry stored was no longer the one it validated. A 304 answer
    carries the 304's own Freshness and Fresh-After, never a stored one.

    Three wrong stores for fresh-after-store: `steps_aside_for_fresh_after`
    sends a GET carrying Fresh-After with no validators and stores nothing
    for it (bc3-ios's allowlisting store); `keeps_freshness_claims` stores
    whole headers and answers a 304 with them; `answers_fresh_after_from_store`
    keys on the policy in the call's options and ignores request headers, so
    it answers a default-policy GET carrying Fresh-After and no-cache from a
    fresh entry.
    A fourth, `strips_claims_from_answer`, also strips them from the live 2xx
    it returns, so the SDK can neither capture the token nor judge require.
    """

    def __init__(
        self,
        mode,
        client=None,
        *,
        validates=False,
        late_304_unconditional=False,
        steps_aside_for_fresh_after=False,
        keeps_freshness_claims=False,
        answers_fresh_after_from_store=False,
        strips_claims_from_answer=False,
    ):
        self.mode = mode
        self.store = {}
        self.answered = []
        self.revalidated = []
        self.late_304s = []
        self.validates = validates
        self.late_304_unconditional = late_304_unconditional
        self.steps_aside_for_fresh_after = steps_aside_for_fresh_after
        self.keeps_freshness_claims = keeps_freshness_claims
        self.answers_fresh_after_from_store = answers_fresh_after_from_store
        self.strips_claims_from_answer = strips_claims_from_answer
        self.client = client or httpx.Client(follow_redirects=False)

    def store_answers(self, path):
        return self.answered.count(path)

    def _policy(self, request):
        # The store keying on the policy option reads Cache-Control from the
        # call's options alone, ignoring the request's own headers.
        source = (
            request.request_options.headers.items() if self.answers_fresh_after_from_store else request.headers.items()
        )
        directives = ",".join(v for k, v in source if k.lower() == "cache-control").lower()
        if "only-if-cached" in directives:
            return "cache_only"
        if "no-cache" in directives:
            return "network_only"
        if _carries_fresh_after(request) and not self.answers_fresh_after_from_store:
            return "network_only"
        return "default"

    def _steps_aside(self, request):
        return self.steps_aside_for_fresh_after and request.method == "GET" and _carries_fresh_after(request)

    def _stored(self, request):
        """The stored answer, or None to go to the origin; a cache-only miss raises."""
        if request.method != "GET":
            return None
        policy = self._policy(request)
        if policy != "network_only" and request.url in self.store and self._prior(request) is None:
            self.answered.append(httpx.URL(request.url).path)
            return self.store[request.url]
        if policy == "cache_only":
            raise ExecutorCacheMiss()
        return None

    def _prior(self, request):
        """With validates, the ETagged entry a default-policy or network-only GET revalidates, or None."""
        if not self.validates or request.method != "GET" or self._policy(request) == "cache_only":
            return None
        if self._steps_aside(request):
            return None
        entry = self.store.get(request.url)
        return entry if entry is not None and _etag(entry) else None

    @staticmethod
    def _sent(request, prior):
        if prior is None:
            return request
        return dataclasses.replace(request, headers={**request.headers, "If-None-Match": _etag(prior)})

    def _answered(self, request, prior, response):
        if prior is None or response.status != 304:
            return self._kept(request, response)
        self.revalidated.append(httpx.URL(request.url).path)
        live = self.store.get(request.url)
        if live is None or _etag(live) != _etag(prior):
            self.late_304s.append(httpx.URL(request.url).path)
        if self.late_304_unconditional or (live is not None and _etag(live) == _etag(prior)):
            self.store[request.url] = prior
        if self.keeps_freshness_claims:
            return prior
        own = [(k, v) for k, v in _pairs(response.headers) if k.lower() in _CLAIMS]
        return dataclasses.replace(prior, headers=list(_pairs(prior.headers)) + own)

    def _kept(self, request, response):
        """Stores what its mode keeps, never a freshness claim, and returns the
        response as it came (claims stripped only by `strips_claims_from_answer`)."""
        if request.method != "GET" or self._steps_aside(request):
            return response
        if 200 <= response.status <= 299 and "no-store" in (_header_of(response, "cache-control") or ""):
            return response
        entry = response if self.keeps_freshness_claims else _without_claims(response)
        if self.strips_claims_from_answer:
            response = entry
        kept = 200 <= entry.status <= 399
        if self.mode == "keeps_what_the_origin_sent":
            if kept:
                self.store[request.url] = entry
        elif self.mode == "stores_every_status":
            self.store[request.url] = entry
        elif self.mode == "drops_on_error":
            if kept:
                self.store[request.url] = entry
            else:
                self.store.pop(request.url, None)
        elif self.mode == "keeps_redirects_as_200":
            if 200 <= entry.status <= 299:
                self.store[request.url] = entry
            elif 300 <= entry.status <= 399:
                self.store[request.url] = dataclasses.replace(entry, status=200)
        return response

    @staticmethod
    def _send_args(request):
        content = request.body.read() if request.body is not None else None
        return {"headers": list(request.headers.items()), "content": content}

    @staticmethod
    def _response(response):
        return ExecutorResponse(response.status_code, list(response.headers.multi_items()), response.content)

    def execute(self, request):
        stored = self._stored(request)
        if stored is not None:
            return stored
        prior = self._prior(request)
        sent = self._sent(request, prior)
        response = self.client.request(sent.method, sent.url, **self._send_args(sent))
        return self._answered(request, prior, self._response(response))


class _AsyncStoring(_Storing):
    def __init__(self, mode, **knobs):
        super().__init__(mode, httpx.AsyncClient(follow_redirects=False), **knobs)

    async def execute(self, request):  # type: ignore[override]
        stored = self._stored(request)
        if stored is not None:
            return stored
        prior = self._prior(request)
        sent = self._sent(request, prior)
        response = await self.client.request(sent.method, sent.url, **self._send_args(sent))
        return self._answered(request, prior, self._response(response))


def _etag(response):
    return _header_of(response, "etag")


def _header_of(response, name):
    return next((v for k, v in _pairs(response.headers) if k.lower() == name), None)


#: The freshness claims a store never keeps (SPEC section 13 "Reads that carry Fresh-After").
_CLAIMS = ("freshness", "fresh-after")


def _without_claims(response):
    return dataclasses.replace(
        response, headers=[(k, v) for k, v in _pairs(response.headers) if k.lower() not in _CLAIMS]
    )


def _carries_fresh_after(request):
    return any(k.lower() == "fresh-after" for k in request.headers)


class _OneAtATime:
    """Sends one request at a time, as an executor on a single connection does."""

    def __init__(self, inner):
        self.inner = inner
        self.lock = threading.Lock()

    def execute(self, request):
        with self.lock:
            return self.inner.execute(request)


#: The waits between a slow-retrying double's resends: three, as Ktor's
#: HttpRequestRetry default makes, scaled down so the whole suite stays quick.
_RETRY_WAITS_S = (0.1, 0.2, 0.4)


class _SlowRetrying:
    """An app executor whose retry policy resends an idempotent request
    answered 5xx up to three more times, really waiting between attempts
    (SPEC §13 rule 2 allows it), over `inner`. It counts every attempt and
    every resend by path."""

    def __init__(self, inner):
        self.inner = inner
        self.attempts = {}
        self.resends = {}

    def _count(self, request, counts):
        path = httpx.URL(request.url).path
        counts[path] = counts.get(path, 0) + 1

    def _retries(self, request, response):
        return request.idempotent and 500 <= response.status <= 599

    def execute(self, request):
        self._count(request, self.attempts)
        response = self.inner.execute(request)
        for wait in _RETRY_WAITS_S:
            if not self._retries(request, response):
                break
            time.sleep(wait)
            self._count(request, self.attempts)
            self._count(request, self.resends)
            response = self.inner.execute(request)
        return response


class _AsyncSlowRetrying(_SlowRetrying):
    async def execute(self, request):  # type: ignore[override]
        self._count(request, self.attempts)
        response = await self.inner.execute(request)
        for wait in _RETRY_WAITS_S:
            if not self._retries(request, response):
                break
            await asyncio.sleep(wait)
            self._count(request, self.attempts)
            self._count(request, self.resends)
            response = await self.inner.execute(request)
        return response


class _SendsCacheOnlyPlain:
    """Sends the cache-only reads `breaks` picks without the directive (header
    and options both), throws the origin's answer away and reports a miss."""

    def __init__(self, inner, breaks):
        self.inner = inner
        self.breaks = breaks

    def execute(self, request):
        if "only-if-cached" not in (request.headers.get("Cache-Control") or "") or not self.breaks(request):
            return self.inner.execute(request)
        headers = {k: v for k, v in request.headers.items() if k.lower() != "cache-control"}
        self.inner.execute(dataclasses.replace(request, headers=headers, request_options=RequestOptions()))
        raise ExecutorCacheMiss()


# -- second-review findings ---------------------------------------------------


class _Ends(BasecampHooks):
    def __init__(self):
        self.events = []

    def on_request_start(self, info):
        self.events.append("start")

    def on_request_end(self, info, result):
        self.events.append(("end", type(result.error).__name__ if result.error else None))


def _boom(request):
    raise ValueError("configure failed")


class TestRequestEndAlwaysFires:
    def test_a_configure_error_ends_the_request_hook(self):
        hooks = _Ends()
        client = Client(
            access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(lambda r: httpx.Response(200))
        )
        with pytest.raises(ValueError):
            client.http.get("/999/projects.json", request_options=RequestOptions(configure=_boom))
        assert hooks.events == ["start", ("end", "ValueError")]

    def test_an_unopenable_file_body_ends_the_request_hook(self, tmp_path):
        hooks = _Ends()

        def handler(request):
            request.read()
            return httpx.Response(201, json={})

        client = Client(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(handler))
        with pytest.raises(OSError):
            client.http.execute(
                ExecutorRequest(
                    method="POST",
                    url=f"{BASE}/999/attachments.json",
                    headers={"User-Agent": "u", "Content-Type": "application/octet-stream"},
                    body=RequestBody.from_file(tmp_path / "missing.bin"),
                )
            )
        assert hooks.events == ["start", ("end", "FileNotFoundError")]

    @pytest.mark.asyncio
    async def test_async_a_configure_error_ends_the_request_hook(self):
        hooks = _Ends()
        client = AsyncClient(
            access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(lambda r: httpx.Response(200))
        )
        with pytest.raises(ValueError):
            await client.http.get("/999/projects.json", request_options=RequestOptions(configure=_boom))
        assert hooks.events == ["start", ("end", "ValueError")]


class TestHandleErrorWithoutARequest:
    def test_sync(self):
        error = Client(access_token="t", config=FAST).http._handle_error(httpx.Response(500))
        assert isinstance(error, ApiError)

    def test_async(self):
        error = AsyncClient(access_token="t", config=FAST).http._handle_error(httpx.Response(500))
        assert isinstance(error, ApiError)


class TestConfigureOrigin:
    def _client(self, calls):
        return Client(
            access_token="t",
            config=FAST,
            transport=httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(200, json=[])),
        )

    def test_moving_to_port_zero_is_refused(self):
        calls = []

        def to_port_zero(request):
            request.url = request.url.copy_with(port=0)

        with pytest.raises(UsageError, match="origin"):
            self._client(calls).http.get("/999/projects.json", request_options=RequestOptions(configure=to_port_zero))
        assert calls == []

    def test_an_undecodable_host_is_a_usage_error(self):
        calls = []

        def to_bad_host(request):
            request.url = httpx.URL("https://xn--a.example/999/projects.json")

        with pytest.raises(UsageError):
            self._client(calls).http.get("/999/projects.json", request_options=RequestOptions(configure=to_bad_host))
        assert calls == []


class TestDownloadFailureKeepsNoContext:
    SIGNED = "https://signed.storage.example/doc.pdf?sig=secret"

    def test_sync(self):
        ex = Recording(ConnectionError(self.SIGNED))
        with pytest.raises(NetworkError) as info:
            account(ex).download_url(f"{BASE}/999/blobs/abc/download/doc.pdf")
        assert info.value.__cause__ is None
        assert info.value.__context__ is None

    @pytest.mark.asyncio
    async def test_async(self):
        class Raising:
            async def execute(self, request):
                raise ConnectionError(TestDownloadFailureKeepsNoContext.SIGNED)

        with pytest.raises(NetworkError) as info:
            await (
                AsyncClient(executor=Raising(), config=FAST)
                .for_account("999")
                .download_url(f"{BASE}/999/blobs/abc/download/doc.pdf")
            )
        assert info.value.__cause__ is None
        assert info.value.__context__ is None


class TestWithContentType:
    @pytest.mark.parametrize("bad", ["text/plain\r\nX-Injected: 1", "a\nb", "a\0b", 7])
    def test_refuses_what_the_constructor_refuses(self, bad):
        with pytest.raises(UsageError):
            RequestBody.from_bytes(b"x").with_content_type(bad)

    def test_keeps_a_valid_type(self):
        assert RequestBody.from_bytes(b"x").with_content_type("text/plain").content_type == "text/plain"


class TestRevalidatingRefusesNonOptions:
    def test_direct(self):
        from basecamp.services._edit import revalidating

        with pytest.raises(UsageError):
            revalidating({"headers": {}})  # type: ignore[arg-type]


class TestCacheMissCountsServerHits:
    def _retrying(self, inner):
        class RetryingOn504:
            def execute(self, request):
                response = inner.execute(request)
                for _ in range(2):
                    if response.status != 504:
                        break
                    response = inner.execute(request)
                return response

        return RetryingOn504()

    def test_an_executor_that_retries_a_cache_miss_fails(self):
        report = run_executor_conformance(self._retrying(DefaultExecutor(access_token="t", config=LOOPBACK)))
        assert report.case("cache-miss").status == FAILED
        assert report.case("sends-as-given").status == PASSED

    def test_an_executor_that_retries_only_the_clients_miss_fails(self):
        # The second half on its own: the raw-request half sees one hit, so
        # only the client-path count can catch this executor.
        inner = DefaultExecutor(access_token="t", config=LOOPBACK)

        class RetryingProjects:
            def execute(self, request):
                response = inner.execute(request)
                if "/projects/" in request.url and response.status == 504:
                    inner.execute(request)
                    response = inner.execute(request)
                return response

        case = run_executor_conformance(RetryingProjects()).case("cache-miss")
        assert case.status == FAILED
        assert "client's only-if-cached miss reached the server 3 times" in case.detail

    @pytest.mark.asyncio
    async def test_async_an_executor_that_retries_a_cache_miss_fails(self):
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)

        class RetryingOn504:
            async def execute(self, request):
                response = await inner.execute(request)
                for _ in range(2):
                    if response.status != 504:
                        break
                    response = await inner.execute(request)
                return response

        report = await run_executor_conformance_async(RetryingOn504())
        assert report.case("cache-miss").status == FAILED
        assert report.case("sends-as-given").status == PASSED


# -- round 3: the walk rule, malformed replies, async callables -----------------

OTHER = "https://other.example"


class _HookEnds(BasecampHooks):
    def __init__(self):
        self.ends = []

    def on_request_end(self, info, result):
        self.ends.append(type(result.error).__name__ if result.error else None)


def _default_stack_walk_error(next_url):
    def handler(request):
        return httpx.Response(200, json=[{"id": 1}], headers={"Link": f'<{next_url}>; rel="next"'})

    client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
    with pytest.raises(ApiError) as info:
        client.for_account("999").projects.list()
    return info.value


class TestWalkRule:
    def test_a_relative_link_after_a_cross_origin_redirect_is_refused_as_the_default_stack_refuses(self):
        ex = Recording(ok([{"id": 1}], headers={"Link": '<?page=2>; rel="next"'}, url=f"{OTHER}/999/projects.json"))
        with pytest.raises(ApiError) as info:
            account(ex).projects.list()
        assert len(ex.requests) == 1
        expected = _default_stack_walk_error(f"{OTHER}/999/projects.json?page=2")
        assert (type(info.value), str(info.value), info.value.code) == (
            type(expected),
            str(expected),
            expected.code,
        )

    def test_an_absolute_link_back_to_the_api_origin_after_a_redirect_is_followed(self):
        page2 = f"{BASE}/999/projects.json?page=2"
        ex = Recording(
            ok([{"id": 1}], headers={"Link": f'<{page2}>; rel="next"'}, url=f"{OTHER}/999/projects.json"),
            ok([{"id": 2}]),
        )
        result = account(ex).projects.list()
        assert [p["id"] for p in result] == [1, 2]
        assert [r.url for r in ex.requests] == [f"{BASE}/999/projects.json", page2]

    def test_an_absolute_cross_origin_link_is_refused_as_the_default_stack_refuses(self):
        target = f"{OTHER}/999/projects.json?page=2"
        ex = Recording(ok([{"id": 1}], headers={"Link": f'<{target}>; rel="next"'}))
        with pytest.raises(ApiError) as info:
            account(ex).projects.list()
        assert len(ex.requests) == 1
        expected = _default_stack_walk_error(target)
        assert (type(info.value), str(info.value)) == (type(expected), str(expected))

    @pytest.mark.asyncio
    async def test_async_relative_link_after_a_cross_origin_redirect_is_refused(self):
        ex = AsyncRecording(
            ok([{"id": 1}], headers={"Link": '<?page=2>; rel="next"'}, url=f"{OTHER}/999/projects.json")
        )
        with pytest.raises(ApiError) as info:
            await AsyncClient(executor=ex, config=FAST).for_account("999").projects.list()
        assert len(ex.requests) == 1
        expected = _default_stack_walk_error(f"{OTHER}/999/projects.json?page=2")
        assert (type(info.value), str(info.value)) == (type(expected), str(expected))

    @pytest.mark.asyncio
    async def test_async_absolute_link_back_to_the_api_origin_is_followed(self):
        page2 = f"{BASE}/999/projects.json?page=2"
        ex = AsyncRecording(
            ok([{"id": 1}], headers={"Link": f'<{page2}>; rel="next"'}, url=f"{OTHER}/999/projects.json"),
            ok([{"id": 2}]),
        )
        await AsyncClient(executor=ex, config=FAST).for_account("999").projects.list()
        assert [r.url for r in ex.requests] == [f"{BASE}/999/projects.json", page2]


_MALFORMED = [
    pytest.param(ExecutorResponse(status="200", body=b"{}"), id="str-status"),  # type: ignore[arg-type]
    pytest.param(ExecutorResponse(status=True, body=b"{}"), id="bool-status"),
    pytest.param(ExecutorResponse(status=99, body=b"{}"), id="out-of-range-status"),
    # SPEC section 13 "A final status, 200 to 599": a 1xx is an interim response.
    *[pytest.param(ExecutorResponse(status=s, body=b"{}"), id=f"status-{s}") for s in (100, 101, 103, 199, 600)],
    pytest.param(ExecutorResponse(status=200, headers={"X-N": 1}, body=b"{}"), id="int-header-value"),  # type: ignore[dict-item]
    pytest.param(ExecutorResponse(status=200, headers=[("X-N", 1)], body=b"{}"), id="int-header-pair"),  # type: ignore[list-item]
    pytest.param(ExecutorResponse(status=200, headers=7, body=b"{}"), id="int-headers"),  # type: ignore[arg-type]
    pytest.param(ExecutorResponse(status=200, body="{}"), id="str-body"),  # type: ignore[arg-type]
    pytest.param(ExecutorResponse(status=200, body=b"{}", url=5), id="int-url"),  # type: ignore[arg-type]
]


class TestMalformedReply:
    @pytest.mark.parametrize("reply", _MALFORMED)
    def test_is_usage_and_ends_the_hook(self, reply):
        hooks = _HookEnds()
        with pytest.raises(UsageError, match="ExecutorResponse"):
            Client(executor=Recording(reply), config=FAST, hooks=hooks).for_account("999").projects.get(project_id=1)
        assert hooks.ends == ["UsageError"]

    @pytest.mark.asyncio
    @pytest.mark.parametrize("reply", _MALFORMED)
    async def test_async_is_usage_and_ends_the_hook(self, reply):
        hooks = _HookEnds()
        with pytest.raises(UsageError, match="ExecutorResponse"):
            await (
                AsyncClient(executor=AsyncRecording(reply), config=FAST, hooks=hooks)
                .for_account("999")
                .projects.get(project_id=1)
            )
        assert hooks.ends == ["UsageError"]

    def test_a_well_formed_reply_still_passes(self):
        reply = ExecutorResponse(
            status=200, headers=[("Content-Type", "application/json")], body=bytearray(b'{"id": 1}')
        )
        assert account(Recording(reply)).projects.get(project_id=1)["id"] == 1


class _AsyncCall:
    async def __call__(self, request):
        return ok()


class _SyncCall:
    def __call__(self, request):
        return ok()


class _WithExecute:
    def __init__(self, execute):
        self.execute = execute


class TestExecuteCallableObjects:
    def test_a_sync_client_refuses_an_object_with_async_call(self):
        with pytest.raises(UsageError, match="sync execute"):
            Client(executor=_WithExecute(_AsyncCall()), config=FAST)

    def test_an_async_client_takes_an_object_with_async_call(self):
        AsyncClient(executor=_WithExecute(_AsyncCall()), config=FAST)

    def test_an_async_client_refuses_an_object_with_sync_call(self):
        with pytest.raises(UsageError, match="async execute"):
            AsyncClient(executor=_WithExecute(_SyncCall()), config=FAST)

    def test_a_sync_client_takes_an_object_with_sync_call(self):
        Client(executor=_WithExecute(_SyncCall()), config=FAST)


# -- operation hooks fire exactly once per call ---------------------------------


class _OpCounts(BasecampHooks):
    def __init__(self):
        self.starts = 0
        self.ends = []

    def on_operation_start(self, info):
        self.starts += 1

    def on_operation_end(self, info, result):
        self.ends.append(type(result.error).__name__ if result.error else None)


def _ok_json(request):
    body = [{"id": 1}] if request.url.path.endswith("/projects.json") else {"id": 1}
    return httpx.Response(200, json=body)


def _respond(kind):
    """A default-stack handler and an executor answer for each outcome."""
    if kind == "success":
        return _ok_json, None
    if kind == "http-error":
        return (lambda r: httpx.Response(404, json={"error": "nope"})), ExecutorResponse(status=404)
    if kind == "transport-error":

        def refuse(request):
            raise httpx.ConnectError("refused", request=request)

        return refuse, ConnectionError("refused")
    raise AssertionError(kind)


_OUTCOMES = [("success", None), ("http-error", "NotFoundError"), ("transport-error", "NetworkError")]
_CALLS = [
    pytest.param(lambda a: a.projects.get(project_id=1), id="get"),
    pytest.param(lambda a: a.projects.list(), id="walk"),
    pytest.param(lambda a: a.projects.update(project_id=1, name="n"), id="mutation"),
]


class TestOperationHooksOncePerCall:
    @pytest.mark.parametrize(("kind", "error"), _OUTCOMES)
    @pytest.mark.parametrize("call", _CALLS)
    def test_default_stack(self, kind, error, call):
        handler, _ = _respond(kind)
        hooks = _OpCounts()
        a = Client(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(handler)).for_account(
            "999"
        )
        if error is None:
            call(a)
        else:
            with pytest.raises(Exception) as info:
                call(a)
            error = type(info.value).__name__
        assert (hooks.starts, len(hooks.ends)) == (1, 1)
        assert hooks.ends == [error]

    @pytest.mark.parametrize(("kind", "error"), _OUTCOMES)
    @pytest.mark.parametrize("call", _CALLS)
    def test_app_executor(self, kind, error, call):
        _, answer = _respond(kind)
        hooks = _OpCounts()
        ex = Recording(answer if answer is not None else (lambda r: _executor_ok(r)))
        a = Client(executor=ex, config=FAST, hooks=hooks).for_account("999")
        if error is None:
            call(a)
        else:
            with pytest.raises(Exception) as info:
                call(a)
            error = type(info.value).__name__
        assert (hooks.starts, len(hooks.ends)) == (1, 1)
        assert hooks.ends == [error]

    @pytest.mark.parametrize("call", _CALLS)
    def test_default_stack_interrupt(self, call):
        def interrupt(request):
            raise KeyboardInterrupt

        hooks = _OpCounts()
        a = Client(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(interrupt)).for_account(
            "999"
        )
        with pytest.raises(KeyboardInterrupt):
            call(a)
        assert (hooks.starts, hooks.ends) == (1, ["KeyboardInterrupt"])

    @pytest.mark.parametrize("call", _CALLS)
    def test_app_executor_interrupt(self, call):
        hooks = _OpCounts()
        a = Client(executor=Recording(KeyboardInterrupt()), config=FAST, hooks=hooks).for_account("999")
        with pytest.raises(KeyboardInterrupt):
            call(a)
        assert (hooks.starts, hooks.ends) == (1, ["KeyboardInterrupt"])


def _executor_ok(request):
    body = [{"id": 1}] if request.url.split("?")[0].endswith("/projects.json") else {"id": 1}
    return ok(body)


_ASYNC_CALLS = [
    pytest.param(lambda a: a.projects.get(project_id=1), id="get"),
    pytest.param(lambda a: a.projects.list(), id="walk"),
    pytest.param(lambda a: a.projects.update(project_id=1, name="n"), id="mutation"),
]


class TestAsyncOperationHooksOncePerCall:
    @pytest.mark.asyncio
    @pytest.mark.parametrize(("kind", "error"), _OUTCOMES)
    @pytest.mark.parametrize("call", _ASYNC_CALLS)
    async def test_default_stack(self, kind, error, call):
        handler, _ = _respond(kind)
        hooks = _OpCounts()
        a = AsyncClient(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(handler)).for_account(
            "999"
        )
        if error is None:
            await call(a)
        else:
            with pytest.raises(Exception) as info:
                await call(a)
            error = type(info.value).__name__
        assert (hooks.starts, hooks.ends) == (1, [error])

    @pytest.mark.asyncio
    @pytest.mark.parametrize(("kind", "error"), _OUTCOMES)
    @pytest.mark.parametrize("call", _ASYNC_CALLS)
    async def test_app_executor(self, kind, error, call):
        _, answer = _respond(kind)
        hooks = _OpCounts()
        ex = AsyncRecording(answer if answer is not None else _executor_ok)
        a = AsyncClient(executor=ex, config=FAST, hooks=hooks).for_account("999")
        if error is None:
            await call(a)
        else:
            with pytest.raises(Exception) as info:
                await call(a)
            error = type(info.value).__name__
        assert (hooks.starts, hooks.ends) == (1, [error])

    async def _cancelled(self, a, call, started):
        task = asyncio.ensure_future(call(a))
        await asyncio.wait_for(started.wait(), 5)
        task.cancel()
        with pytest.raises(asyncio.CancelledError):
            await task

    @pytest.mark.asyncio
    @pytest.mark.parametrize("call", _ASYNC_CALLS)
    async def test_default_stack_cancellation(self, call):
        started = asyncio.Event()

        async def hold(request):
            started.set()
            await asyncio.Event().wait()

        hooks = _OpCounts()
        a = AsyncClient(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(hold)).for_account(
            "999"
        )
        await self._cancelled(a, call, started)
        assert (hooks.starts, hooks.ends) == (1, ["CancelledError"])

    @pytest.mark.asyncio
    @pytest.mark.parametrize("call", _ASYNC_CALLS)
    async def test_app_executor_cancellation(self, call):
        started = asyncio.Event()

        class Holding:
            async def execute(self, request):
                started.set()
                await asyncio.Event().wait()

        hooks = _OpCounts()
        a = AsyncClient(executor=Holding(), config=FAST, hooks=hooks).for_account("999")
        await self._cancelled(a, call, started)
        assert (hooks.starts, hooks.ends) == (1, ["CancelledError"])


class TestDownloadOperationHooksOncePerCall:
    def test_interrupt(self):
        hooks = _OpCounts()
        a = Client(executor=Recording(KeyboardInterrupt()), config=FAST, hooks=hooks).for_account("999")
        with pytest.raises(KeyboardInterrupt):
            a.download_url(f"{BASE}/999/blobs/abc/download/x.txt")
        assert (hooks.starts, hooks.ends) == (1, ["KeyboardInterrupt"])

    @pytest.mark.asyncio
    async def test_async_cancellation(self):
        started = asyncio.Event()

        class Holding:
            async def execute(self, request):
                started.set()
                await asyncio.Event().wait()

        hooks = _OpCounts()
        a = AsyncClient(executor=Holding(), config=FAST, hooks=hooks).for_account("999")
        task = asyncio.ensure_future(a.download_url(f"{BASE}/999/blobs/abc/download/x.txt"))
        await asyncio.wait_for(started.wait(), 5)
        task.cancel()
        with pytest.raises(asyncio.CancelledError):
            await task
        assert (hooks.starts, hooks.ends) == (1, ["CancelledError"])


# -- round 4: the conformance suite's own checks, request hooks on cancellation --

from basecamp import testing as _conformance  # noqa: E402
from basecamp.errors import BasecampError  # noqa: E402


class _Wrap:
    """A sync executor over the default one, with one behaviour changed."""

    def __init__(self, change):
        self.inner = DefaultExecutor(access_token="t", config=LOOPBACK)
        self.change = change
        self.requests = []

    def execute(self, request):
        self.requests.append(request)
        return self.change(self.inner, request)


def _with_agent(agent):
    def change(inner, request):
        headers = [(k, v) for k, v in request.headers.items() if k.lower() != "user-agent"] + [("User-Agent", agent)]
        return inner.execute(
            ExecutorRequest(
                method=request.method,
                url=request.url,
                headers=headers,
                body=request.body,
                idempotent=request.idempotent,
                operation=request.operation,
                operation_id=request.operation_id,
                request_options=request.request_options,
                retry_policy=request.retry_policy,
            )
        )

    return change


class TestConformanceRound4:
    def test_the_client_config_keeps_the_default_retries(self):
        assert _conformance._config("http://127.0.0.1:1").max_retries == Config().max_retries

    def test_a_raised_503_fails_non_idempotent_once(self):
        def change(inner, request):
            if request.url.endswith("/projects/503.json"):
                raise ConnectionError("dropped")
            return inner.execute(request)

        case = run_executor_conformance(_Wrap(change)).case("non-idempotent-once")
        assert case.status == FAILED
        assert "not api_error 503" in case.detail

    @pytest.mark.parametrize(
        ("agent", "status"),
        [
            ("", FAILED),
            ("MyApp/2.1, basecamp-executor-conformance", FAILED),
            ("MyApp/2.1 (linux; x64, arm) basecamp-executor-conformance", PASSED),
            ("MyApp/2.1 (a \\) , b) basecamp-executor-conformance", PASSED),
        ],
    )
    def test_the_user_agent_value(self, agent, status):
        report = run_executor_conformance(_Wrap(_with_agent(agent)))
        assert report.case("sends-as-given").status == status, str(report)

    def test_a_folded_user_agent_is_a_joined_list(self):
        assert _conformance._is_joined_list("MyApp/2.1\r\n basecamp")
        assert not _conformance._is_joined_list("MyApp/2.1 (a, b) basecamp")

    def test_sending_twice_fails_sends_as_given(self):
        def change(inner, request):
            if request.url.split("?")[0].endswith("/sends"):
                inner.execute(request)
            return inner.execute(request)

        case = run_executor_conformance(_Wrap(change)).case("sends-as-given")
        assert case.status == FAILED
        assert "2 times" in case.detail

    def test_direct_statuses_are_not_marked_idempotent(self):
        wrap = _Wrap(lambda inner, request: inner.execute(request))
        assert run_executor_conformance(wrap).passed
        direct = [r for r in wrap.requests if "/status/" in r.url]
        assert len(direct) == len(_conformance.STATUS_CODES)
        assert not any(r.idempotent for r in direct)

    def test_a_mapped_error_without_its_status_fails(self):
        with pytest.raises(_conformance._Failed, match="http_status"):
            _conformance._check_mapped(503, ApiError("x", http_status=500))

    def test_a_retryable_cache_miss_fails(self):
        def change(inner, request):
            if request.url.endswith(f"/projects/{_conformance._CACHE_PROJECT}.json"):
                raise BasecampError("miss", code="cache_miss", retryable=True)
            return inner.execute(request)

        case = run_executor_conformance(_Wrap(change)).case("cache-miss")
        assert case.status == FAILED
        assert "retryable" in case.detail

    @pytest.mark.asyncio
    async def test_a_held_wait_that_times_out_cancels_the_call(self, monkeypatch):
        monkeypatch.setattr(_conformance, "_HOLD_WAIT_S", 0.2)
        inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)
        outcome = []

        class NeverSends:
            async def execute(self, request):
                if request.url.endswith(f"/projects/{_conformance._HOLD_PROJECT}.json"):
                    try:
                        await asyncio.Event().wait()
                    except asyncio.CancelledError:
                        outcome.append("cancelled")
                        raise
                return await inner.execute(request)

        report = await run_executor_conformance_async(NeverSends())
        assert report.case("cancellation").status == FAILED
        assert outcome == ["cancelled"]


class _ReqCounts(BasecampHooks):
    def __init__(self):
        self.starts = 0
        self.ends = []

    def on_request_start(self, info):
        self.starts += 1

    def on_request_end(self, info, result):
        self.ends.append(type(result.error).__name__ if result.error else None)


class TestRequestHooksOnCancellation:
    @pytest.mark.parametrize("call", _CALLS)
    def test_default_stack_interrupt(self, call):
        def interrupt(request):
            raise KeyboardInterrupt

        hooks = _ReqCounts()
        a = Client(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(interrupt)).for_account(
            "999"
        )
        with pytest.raises(KeyboardInterrupt):
            call(a)
        assert (hooks.starts, len(hooks.ends)) == (1, 1)

    @pytest.mark.parametrize("call", _CALLS)
    def test_app_executor_interrupt(self, call):
        hooks = _ReqCounts()
        a = Client(executor=Recording(KeyboardInterrupt()), config=FAST, hooks=hooks).for_account("999")
        with pytest.raises(KeyboardInterrupt):
            call(a)
        assert (hooks.starts, len(hooks.ends)) == (1, 1)

    async def _cancel(self, a, call, started):
        task = asyncio.ensure_future(call(a))
        await asyncio.wait_for(started.wait(), 5)
        task.cancel()
        with pytest.raises(asyncio.CancelledError):
            await task

    @pytest.mark.asyncio
    @pytest.mark.parametrize("call", _ASYNC_CALLS)
    async def test_default_stack_cancellation(self, call):
        started = asyncio.Event()

        async def hold(request):
            started.set()
            await asyncio.Event().wait()

        hooks = _ReqCounts()
        a = AsyncClient(access_token="t", config=FAST, hooks=hooks, transport=httpx.MockTransport(hold)).for_account(
            "999"
        )
        await self._cancel(a, call, started)
        assert (hooks.starts, len(hooks.ends)) == (1, 1)

    @pytest.mark.asyncio
    @pytest.mark.parametrize("call", _ASYNC_CALLS)
    async def test_app_executor_cancellation(self, call):
        started = asyncio.Event()

        class Holding:
            async def execute(self, request):
                started.set()
                await asyncio.Event().wait()

        hooks = _ReqCounts()
        a = AsyncClient(executor=Holding(), config=FAST, hooks=hooks).for_account("999")
        await self._cancel(a, call, started)
        assert (hooks.starts, len(hooks.ends)) == (1, 1)


class TestDefaultExecutorSendsHeadersAsGiven:
    """The ExecutorRequest's headers are final: the caller's request_options
    headers are not applied a second time over what an app changed."""

    def _sent(self, headers, options):
        seen = []

        def handler(request):
            seen.append(request)
            return httpx.Response(200, json={})

        client = Client(access_token="t", config=FAST, transport=httpx.MockTransport(handler))
        client.http.execute(
            ExecutorRequest(method="GET", url=f"{BASE}/999/x", headers=headers, request_options=options)
        )
        assert len(seen) == 1
        return seen[0].headers

    def test_an_executor_changed_caller_header_is_not_reapplied(self):
        sent = self._sent(
            {"User-Agent": "u", "X-Caller": "changed-by-app"}, RequestOptions(headers={"X-Caller": "original"})
        )
        assert sent.get_list("x-caller") == ["changed-by-app"]

    def test_an_executor_dropped_caller_header_stays_dropped(self):
        sent = self._sent({"User-Agent": "u"}, RequestOptions(headers={"X-Caller": "original"}))
        assert "x-caller" not in sent


# -- not_modified: an executor's revalidation reaches the hooks -----------------


class _Results(BasecampHooks):
    def __init__(self):
        self.results = []

    def on_request_end(self, info, result):
        self.results.append(result)


def _flagged(status=200, body=None):
    return dataclasses.replace(ok(body, status=status), not_modified=True)


class TestNotModified:
    def test_it_defaults_to_false_and_the_positional_fields_are_unchanged(self):
        response = ExecutorResponse(200, {"ETag": '"x"'}, b"{}", "https://example.test/x")
        assert response.not_modified is False
        assert (response.status, response.body, response.url) == (200, b"{}", "https://example.test/x")
        assert ExecutorResponse(200, not_modified=True).not_modified is True

    def _from_cache(self, answer, call=lambda a: a.projects.get(project_id=1)):
        hooks = _Results()
        error = None
        try:
            call(Client(executor=Recording(answer), config=FAST, hooks=hooks).for_account("999"))
        except Exception as e:  # noqa: BLE001
            error = e
        assert len(hooks.results) == 1
        return hooks.results[0].from_cache, error

    def test_a_flagged_get_2xx_is_reported_from_cache(self):
        assert self._from_cache(_flagged()) == (True, None)

    def test_an_unflagged_get_2xx_is_not(self):
        assert self._from_cache(ok()) == (False, None)

    def test_the_flag_is_ignored_on_a_non_get(self):
        from_cache, error = self._from_cache(_flagged(201), lambda a: a.projects.create(name="x"))
        assert (from_cache, error) == (False, None)

    def test_the_flag_is_ignored_on_a_non_2xx(self):
        from_cache, error = self._from_cache(_flagged(404))
        assert from_cache is False
        assert getattr(error, "code", None) == "not_found"

    def test_a_returned_304_is_api_error_whatever_the_flag(self):
        from_cache, error = self._from_cache(dataclasses.replace(ExecutorResponse(304), not_modified=True))
        assert from_cache is False
        assert isinstance(error, ApiError) and error.code == "api_error" and error.http_status == 304

    def test_only_true_counts(self):
        assert self._from_cache(dataclasses.replace(ok(), not_modified=1)) == (False, None)

    def test_the_default_stack_never_reports_from_cache(self):
        # Client() without an executor keeps no ETag store (SPEC section 13): nothing it answers is a revalidation.
        hooks = _Results()
        with respx.mock:
            respx.get(f"{BASE}/999/projects/1.json").mock(return_value=httpx.Response(200, json={"id": 1}))
            Client(access_token="t", config=FAST, hooks=hooks).for_account("999").projects.get(project_id=1)
        assert [r.from_cache for r in hooks.results] == [False]

    @pytest.mark.asyncio
    async def test_async_a_flagged_get_2xx_is_reported_from_cache(self):
        hooks = _Results()
        client = AsyncClient(executor=AsyncRecording(_flagged()), config=FAST, hooks=hooks).for_account("999")
        await client.projects.get(project_id=1)
        assert [r.from_cache for r in hooks.results] == [True]

    @pytest.mark.asyncio
    async def test_async_the_flag_is_ignored_on_a_non_2xx(self):
        hooks = _Results()
        client = AsyncClient(executor=AsyncRecording(_flagged(503)), config=FAST, hooks=hooks).for_account("999")
        with pytest.raises(ApiError):
            await client.projects.get(project_id=1)
        assert [r.from_cache for r in hooks.results] == [False]


class _Returns:
    """Wraps an executor and keeps what it returned for the probe's resource."""

    def __init__(self, inner):
        self.inner = inner
        self.probed = []

    def _keep(self, request, response):
        if request.url.endswith(_PROBE_PATH):
            self.probed.append(response)
        return response


class _ReturnsSync(_Returns):
    def execute(self, request):
        return self._keep(request, self.inner.execute(request))


class _ReturnsAsync(_Returns):
    async def execute(self, request):
        return self._keep(request, await self.inner.execute(request))


class _Lying:
    """Sets not_modified on whatever the default executor got: a fresh 200 included."""

    def __init__(self):
        self.inner = DefaultExecutor(access_token="t", config=LOOPBACK)

    def execute(self, request):
        return dataclasses.replace(self.inner.execute(request), not_modified=True)


class _AsyncLying:
    def __init__(self):
        self.inner = AsyncDefaultExecutor(access_token="t", config=LOOPBACK)

    async def execute(self, request):
        return dataclasses.replace(await self.inner.execute(request), not_modified=True)


class _ServesStoredAsRevalidated:
    """Answers a stored GET without asking the origin, and says it was revalidated."""

    def __init__(self):
        self.inner = DefaultExecutor(access_token="t", config=LOOPBACK)
        self.stored = {}

    def execute(self, request):
        stored = self.stored.get(request.url) if request.method == "GET" else None
        if stored is not None:
            return dataclasses.replace(stored, not_modified=True)
        response = self.inner.execute(request)
        if request.method == "GET" and response.status == 200:
            self.stored[request.url] = response
        return response


class _RevalidatesButRewrites:
    """Revalidates honestly, then flags a 200 whose body is not the stored one."""

    def __init__(self):
        self.inner = TestExecutorConformance()._etag_cache(resolve_304=True, flag=True)

    def execute(self, request):
        response = self.inner.execute(request)
        if response.not_modified:
            return dataclasses.replace(response, body=b'{"id": 0, "name": "revalidated", "rewritten": true}')
        return response


class TestRevalidationProbe:
    def test_the_default_executor_passes_and_never_flags(self):
        executor = _ReturnsSync(DefaultExecutor(access_token="t", config=LOOPBACK))
        report = run_executor_conformance(executor)
        assert report.case("revalidation").status == PASSED, str(report)
        assert [r.not_modified for r in executor.probed] == [False, False]

    @pytest.mark.asyncio
    async def test_the_async_default_executor_passes_and_never_flags(self):
        executor = _ReturnsAsync(AsyncDefaultExecutor(access_token="t", config=LOOPBACK))
        report = await run_executor_conformance_async(executor)
        assert report.case("revalidation").status == PASSED, str(report)
        assert [r.not_modified for r in executor.probed] == [False, False]

    def test_a_caching_executor_that_flags_its_revalidation_passes(self):
        executor = _ReturnsSync(TestExecutorConformance()._etag_cache(resolve_304=True, flag=True))
        report = run_executor_conformance(executor)
        assert report.passed, str(report)
        # The second probe really was a revalidation, and said so.
        assert [r.not_modified for r in executor.probed] == [False, True]
        assert executor.inner.revalidated >= 2

    def test_an_executor_that_flags_a_fresh_200_fails(self):
        report = run_executor_conformance(_Lying())
        case = report.case("revalidation")
        assert case.status == FAILED
        assert "If-None-Match" in case.detail
        assert report.case("sends-as-given").status == PASSED
        assert report.case("statuses-pass-through").status == PASSED

    @pytest.mark.asyncio
    async def test_async_an_executor_that_flags_a_fresh_200_fails(self):
        report = await run_executor_conformance_async(_AsyncLying())
        assert report.case("revalidation").status == FAILED
        assert report.case("statuses-pass-through").status == PASSED

    def test_an_executor_that_flags_an_answer_it_never_asked_the_origin_for_fails(self):
        report = run_executor_conformance(_ServesStoredAsRevalidated())
        case = report.case("revalidation")
        assert case.status == FAILED
        assert "nothing reached the server" in case.detail
        assert report.case("cache-miss").status == PASSED

    def test_an_executor_that_flags_a_body_other_than_the_stored_one_fails(self):
        report = run_executor_conformance(_RevalidatesButRewrites())
        case = report.case("revalidation")
        assert case.status == FAILED
        assert "the second execute" in case.detail and "stored 200" in case.detail
        assert report.case("sends-as-given").status == PASSED


# -- SPEC section 13: the executor's own errors are the app's -------------------


class AppError(Exception):
    """An app's own error type, which the SDK cannot know."""


def _app_error():
    """An AppError raised and caught once, so it carries a cause and a traceback."""
    try:
        try:
            raise OSError("socket closed")
        except OSError as cause:
            raise AppError("offline") from cause
    except AppError as error:
        return error


class Raising:
    def __init__(self, error):
        self.error = error

    def execute(self, request):
        raise self.error


class AsyncRaising(Raising):
    async def execute(self, request):  # type: ignore[override]
        raise self.error


class EndRecorder(BasecampHooks):
    def __init__(self):
        self.errors = []

    def on_request_end(self, info, result):
        self.errors.append(result.error)


def _frames(tb):
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    return names


class TestErrorsPassThrough:
    def test_the_caller_gets_the_executors_own_instance(self):
        error = _app_error()
        cause = error.__cause__
        raised_at = _frames(error.__traceback__)
        hooks = EndRecorder()
        with pytest.raises(AppError) as info:
            Client(executor=Raising(error), config=FAST, hooks=hooks).for_account("999").projects.get(project_id=1)
        assert info.value is error
        assert error.__cause__ is cause
        assert error.args == ("offline",)
        # The traceback still ends where the app first raised it; propagation
        # only adds the frames above, the executor's execute among them.
        frames = _frames(error.__traceback__)
        assert frames[-len(raised_at) :] == raised_at
        assert "execute" in frames
        assert not any(name.startswith("_mapped") for name in frames)
        assert hooks.errors == [error]
        assert hooks.errors[0] is error

    @pytest.mark.asyncio
    async def test_the_async_caller_gets_the_executors_own_instance(self):
        error = _app_error()
        cause = error.__cause__
        hooks = EndRecorder()
        with pytest.raises(AppError) as info:
            await (
                AsyncClient(executor=AsyncRaising(error), config=FAST, hooks=hooks)
                .for_account("999")
                .projects.get(project_id=1)
            )
        assert info.value is error
        assert error.__cause__ is cause
        assert _frames(error.__traceback__)[-1] == "_app_error"
        assert len(hooks.errors) == 1
        assert hooks.errors[0] is error

    def test_a_walks_later_page_passes_it_through(self):
        error = AppError("page two")
        page2 = f"{BASE}/999/projects.json?page=2"
        ex = Recording(ok([{"id": 1}], headers={"Link": f'<{page2}>; rel="next"'}), error)
        with pytest.raises(AppError) as info:
            account(ex).projects.list()
        assert info.value is error
        assert len(ex.requests) == 2

    def test_a_composite_passes_it_through(self):
        error = AppError("offline")
        with pytest.raises(AppError) as info, account(Raising(error)).todos.edit(todo_id=1) as t:
            t.content = "x"
        assert info.value is error

    def test_cache_miss_and_timeout_are_still_translated(self):
        with pytest.raises(CacheMissError):
            account(Raising(ExecutorCacheMiss())).projects.get(project_id=1)
        hooks = EndRecorder()
        with pytest.raises(NetworkError) as info:
            Client(executor=Raising(ExecutorTimeout()), config=FAST, hooks=hooks).for_account("999").projects.get(
                project_id=1
            )
        assert info.value.retryable is True
        assert hooks.errors == [info.value]

    @pytest.mark.asyncio
    async def test_async_cache_miss_and_timeout_are_still_translated(self):
        a = AsyncClient(executor=AsyncRaising(ExecutorCacheMiss()), config=FAST).for_account("999")
        with pytest.raises(CacheMissError):
            await a.projects.get(project_id=1)
        a = AsyncClient(executor=AsyncRaising(ExecutorTimeout()), config=FAST).for_account("999")
        with pytest.raises(NetworkError) as info:
            await a.projects.get(project_id=1)
        assert info.value.retryable is True

    def test_a_download_hop_one_error_is_still_the_fixed_network_error(self):
        error = AppError("https://signed.storage.example/doc.pdf?sig=secret")
        hooks = EndRecorder()
        a = Client(executor=Raising(error), config=FAST, hooks=hooks).for_account("999")
        with pytest.raises(NetworkError) as info:
            a.download_url(f"{BASE}/999/blobs/abc/download/doc.pdf")
        assert info.value is not error
        assert str(info.value) == "Network error"
        assert info.value.__cause__ is None
        assert info.value.__context__ is None
        # on_request_end gets the projection, never the executor's instance.
        assert hooks.errors == [info.value]

    @pytest.mark.asyncio
    async def test_an_async_download_hop_one_error_is_still_the_fixed_network_error(self):
        error = AppError("https://signed.storage.example/doc.pdf?sig=secret")
        hooks = EndRecorder()
        a = AsyncClient(executor=AsyncRaising(error), config=FAST, hooks=hooks).for_account("999")
        with pytest.raises(NetworkError) as info:
            await a.download_url(f"{BASE}/999/blobs/abc/download/doc.pdf")
        assert info.value is not error
        assert str(info.value) == "Network error"
        assert hooks.errors == [info.value]

    def test_a_wrapped_default_executor_still_surfaces_network_for_a_transport_failure(self):
        def refuse(request):
            raise httpx.ConnectError("refused", request=request)

        inner = DefaultExecutor(access_token="t", config=FAST, transport=httpx.MockTransport(refuse))

        class Logging:
            def execute(self, request):
                return inner.execute(request)

        with pytest.raises(NetworkError) as info:
            account(Logging()).projects.get(project_id=1)
        assert info.value.retryable is True

    @pytest.mark.asyncio
    async def test_a_wrapped_async_default_executor_still_surfaces_network_for_a_transport_failure(self):
        def refuse(request):
            raise httpx.ConnectError("refused", request=request)

        inner = AsyncDefaultExecutor(access_token="t", config=FAST, transport=httpx.MockTransport(refuse))

        class Logging:
            async def execute(self, request):
                return await inner.execute(request)

        with pytest.raises(NetworkError) as info:
            await AsyncClient(executor=Logging(), config=FAST).for_account("999").projects.get(project_id=1)
        assert info.value.retryable is True

    def test_expand_mentions_keeps_an_app_errors_message_and_adds_a_note(self):
        error = AppError("offline")
        with pytest.raises(AppError) as info:
            account(Raising(error)).comments.expand_mentions(content="<div>x</div>", person_ids=[8])
        assert info.value is error
        assert error.args == ("offline",)
        assert str(error) == "offline"
        assert error.__notes__ == ["resolving mention for person 8"]

    @pytest.mark.asyncio
    async def test_async_expand_mentions_keeps_an_app_errors_message_and_adds_a_note(self):
        error = AppError("offline")
        a = AsyncClient(executor=AsyncRaising(error), config=FAST).for_account("999")
        with pytest.raises(AppError) as info:
            await a.comments.expand_mentions(content="<div>x</div>", person_ids=[8])
        assert info.value is error
        assert error.args == ("offline",)
        assert str(error) == "offline"
        assert error.__notes__ == ["resolving mention for person 8"]

    def test_the_conformance_case_fails_a_client_that_wraps(self, monkeypatch):
        # Guard the guard: were the client to wrap again, the case must say so.
        from basecamp import _executor_http

        def wrapping(prepared, error):
            return error if isinstance(error, basecamp.BasecampError) else NetworkError("wrapped")

        monkeypatch.setattr(_executor_http._ExecutorHttpBase, "_mapped_exception", staticmethod(wrapping))
        report = run_executor_conformance(DefaultExecutor(access_token="t", config=LOOPBACK))
        assert report.case("errors-pass-through").status == FAILED


class TestAWrappedDefaultExecutorsAuthError:
    """SPEC section 13: what the app's auth strategy raises inside a wrapped
    default executor reaches the caller unchanged, as from a client with no
    executor, unless it is shaped like an outcome."""

    class _Failing:
        def __init__(self, error):
            self.error = error

        def authenticate(self, headers):
            raise self.error

    def test_the_strategys_own_error_is_the_same_instance(self):
        thrown = RuntimeError("keychain locked")
        inner = DefaultExecutor(auth=self._Failing(thrown), config=FAST)

        class Wrapper:
            def execute(self, request):
                return inner.execute(request)

        with pytest.raises(RuntimeError) as raised:
            account(Wrapper()).projects.get(project_id=1)
        assert raised.value is thrown

        with pytest.raises(RuntimeError) as executorless:
            Client(auth=self._Failing(thrown), config=FAST).for_account("999").projects.get(project_id=1)
        assert executorless.value is thrown

    def test_an_outcome_shaped_error_reads_as_that_outcome(self):
        inner = DefaultExecutor(auth=self._Failing(ExecutorTimeout()), config=FAST)

        class Wrapper:
            def execute(self, request):
                return inner.execute(request)

        with pytest.raises(NetworkError) as raised:
            account(Wrapper()).projects.get(project_id=1)
        assert raised.value.retryable
