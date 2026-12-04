"""SPEC section 13, Per-Call Request Options.

Every test drives a real generated operation through a Client built with a
caller transport, the seam an app uses, and records what that transport saw.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest

from basecamp import REQUEST_OPTIONS_EXTENSION, AsyncClient, Client, Config, RequestOptions
from basecamp.auth import StaticTokenProvider
from basecamp.errors import UsageError

BASE = "https://3.basecampapi.com"
PROJECT = {
    "id": 1,
    "status": "active",
    "created_at": "2025-01-01T00:00:00Z",
    "updated_at": "2025-01-01T00:00:00Z",
    "name": "P",
    "url": f"{BASE}/999/projects/1.json",
    "app_url": "https://3.basecamp.com/999/projects/1",
}

# The app's own key: an object nobody else can name.
CACHE_POLICY = object()
SENTINEL = "value-that-must-never-reach-the-wire"


def _respond(script, request: httpx.Request) -> httpx.Response:
    step = script.pop(0) if script else httpx.Response(500)
    if isinstance(step, Exception):
        raise step
    return step


class RecordingTransport(httpx.BaseTransport):
    def __init__(self, *responses):
        self.script = list(responses)
        self.requests: list[httpx.Request] = []

    def handle_request(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        return _respond(self.script, request)

    def options(self) -> list:
        return [r.extensions.get(REQUEST_OPTIONS_EXTENSION) for r in self.requests]


class AsyncRecordingTransport(httpx.AsyncBaseTransport):
    def __init__(self, *responses):
        self.script = list(responses)
        self.requests: list[httpx.Request] = []

    async def handle_async_request(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        return _respond(self.script, request)

    def options(self) -> list:
        return [r.extensions.get(REQUEST_OPTIONS_EXTENSION) for r in self.requests]


class RefreshingProvider(StaticTokenProvider):
    refreshable = True

    def __init__(self):
        super().__init__("old-token")
        self.refreshes = 0

    def access_token(self) -> str:
        return "new-token" if self.refreshes else "old-token"

    def refresh(self) -> bool:
        self.refreshes += 1
        return True


class AsyncRefreshingProvider:
    refreshable = True

    def __init__(self):
        self.refreshes = 0

    async def access_token(self) -> str:
        return "new-token" if self.refreshes else "old-token"

    async def refresh(self) -> bool:
        self.refreshes += 1
        return True


def _config(**kw) -> Config:
    return Config(base_url=BASE, base_delay=0.001, max_jitter=0.0, **kw)


def _account(transport, **kw):
    kw.setdefault("access_token", "test-token")
    return Client(config=_config(), transport=transport, **kw).for_account("999")


def _async_account(transport, **kw):
    kw.setdefault("access_token", "test-token")
    return AsyncClient(config=_config(), transport=transport, **kw).for_account("999")


def _options(seen: list | None = None) -> RequestOptions:
    def configure(request: httpx.Request) -> None:
        if seen is not None:
            seen.append(request)
        request.headers["X-Configured"] = "yes"

    return RequestOptions(
        values={CACHE_POLICY: "cache-then-network", "probe": SENTINEL},
        headers={"X-Request-Tag": "tag-1"},
        configure=configure,
    )


def _assert_carried(transport, options, count):
    assert len(transport.requests) == count
    assert all(o is options for o in transport.options())
    assert all(r.headers["X-Request-Tag"] == "tag-1" for r in transport.requests)
    assert all(r.headers["X-Configured"] == "yes" for r in transport.requests)


class TestPropagation:
    def test_every_retry_attempt(self):
        transport = RecordingTransport(httpx.Response(503), httpx.Response(200, json=[PROJECT]))
        seen: list = []
        options = _options(seen)
        _account(transport).projects.list(request_options=options)
        _assert_carried(transport, options, 2)
        assert seen == transport.requests  # configure ran on every attempt, on the request sent

    def test_network_error_retry(self):
        transport = RecordingTransport(httpx.ConnectError("boom"), httpx.Response(200, json=PROJECT))
        options = _options()
        _account(transport).projects.get(project_id=1, request_options=options)
        _assert_carried(transport, options, 2)

    def test_every_page_of_a_walk(self):
        transport = RecordingTransport(
            httpx.Response(200, json=[PROJECT], headers={"Link": '</999/projects.json?page=2>; rel="next"'}),
            httpx.Response(200, json=[PROJECT]),
        )
        options = _options()
        result = _account(transport).projects.list(request_options=options)
        assert len(result) == 2
        _assert_carried(transport, options, 2)

    def test_refresh_replay_on_a_retried_get(self):
        provider = RefreshingProvider()
        transport = RecordingTransport(httpx.Response(401), httpx.Response(200, json=PROJECT))
        options = _options()
        _account(transport, access_token=None, token_provider=provider).projects.get(
            project_id=1, request_options=options
        )
        assert provider.refreshes == 1
        _assert_carried(transport, options, 2)
        assert transport.requests[1].headers["Authorization"] == "Bearer new-token"

    def test_refresh_replay_on_a_non_idempotent_mutation(self):
        # CreateProject is not idempotent: it takes the single-request path,
        # whose own 401 replay must carry the options too.
        provider = RefreshingProvider()
        transport = RecordingTransport(httpx.Response(401), httpx.Response(201, json=PROJECT))
        options = _options()
        _account(transport, access_token=None, token_provider=provider).projects.create(
            name="P", request_options=options
        )
        assert provider.refreshes == 1
        _assert_carried(transport, options, 2)

    def test_void_operation(self):
        transport = RecordingTransport(httpx.Response(204))
        options = _options()
        _account(transport).projects.trash(project_id=1, request_options=options)
        _assert_carried(transport, options, 1)

    def test_options_do_not_outlive_the_call(self):
        transport = RecordingTransport(httpx.Response(200, json=PROJECT), httpx.Response(200, json=PROJECT))
        account = _account(transport)
        account.projects.get(project_id=1, request_options=_options())
        account.projects.get(project_id=1)
        assert transport.options()[1] is None
        assert "X-Request-Tag" not in transport.requests[1].headers


class TestEveryBaseEntryPoint:
    """The base entry points the generator emits besides _request,
    _request_paginated and _request_void, each one's own get/post site."""

    def test_wrapped_walk_every_page(self):
        page = '</999/reports/users/progress/7.json?page=2>; rel="next"'
        transport = RecordingTransport(
            httpx.Response(200, json={"person": {"id": 7}, "events": [{"id": 1}]}, headers={"Link": page}),
            httpx.Response(200, json={"person": {"id": 7}, "events": [{"id": 2}]}),
        )
        options = _options()
        result = _account(transport).reports.person_progress(person_id=7, request_options=options)
        assert len(result["events"]) == 2
        _assert_carried(transport, options, 2)

    def test_unpaginated_list(self):
        transport = RecordingTransport(httpx.Response(503), httpx.Response(200, json=[]))
        options = _options()
        _account(transport).pings.list(request_options=options)
        _assert_carried(transport, options, 2)

    def test_raw_upload_single_request_path(self):
        # CreateAttachment is not idempotent: post_raw's non-retry branch.
        transport = RecordingTransport(httpx.Response(200, json={"attachable_sgid": "s"}))
        options = _options()
        _account(transport).attachments.create(
            content=b"bytes", content_type="image/png", name="a.png", request_options=options
        )
        _assert_carried(transport, options, 1)
        assert transport.requests[0].headers["Content-Type"] == "image/png"

    def test_multipart_upload_retry_path(self):
        # UpdateAccountLogo is idempotent: request_multipart's retry branch.
        transport = RecordingTransport(httpx.Response(503), httpx.Response(204))
        options = _options()
        _account(transport).account.update_account_logo(
            content=b"bytes", filename="logo.png", content_type="image/png", request_options=options
        )
        _assert_carried(transport, options, 2)


def _generated_service_classes():
    import inspect as _inspect

    import basecamp.generated.services as package

    return [
        c
        for _, c in _inspect.getmembers(package, _inspect.isclass)
        if c.__module__.startswith("basecamp.generated.services.") and not c.__module__.endswith("_base")
    ]


def test_every_generated_operation_takes_request_options_last_and_keyword_only():
    import inspect as _inspect

    methods = [
        (cls.__name__, name, fn)
        for cls in _generated_service_classes()
        for name, fn in vars(cls).items()
        if _inspect.isfunction(fn) and not name.startswith("_")
    ]
    # Every operation, plus each operation's SPEC section 24 link sibling, once on
    # a sync and once on an async class. Counted from the spec, not restated here.
    spec = json.loads((Path(__file__).parents[2] / "openapi.json").read_text(encoding="utf-8"))
    operations = [
        op for item in spec["paths"].values() for op in item.values() if isinstance(op, dict) and "operationId" in op
    ]
    siblings = [op for op in operations if "x-basecamp-link-action" in op]
    assert siblings, "the spec declares link actions; a count of zero means this test stopped seeing them"
    # Each paginated operation's single-page sibling (a `continuation` argument)
    # comes on top of those.
    walks = [m for m in methods if "continuation" not in _inspect.signature(m[2]).parameters]
    assert len(walks) == 2 * (len(operations) + len(siblings))
    assert len(methods) > len(walks)
    for cls_name, name, fn in methods:
        last = list(_inspect.signature(fn).parameters.values())[-1]
        assert last.name == "request_options", f"{cls_name}.{name}"
        assert last.kind is _inspect.Parameter.KEYWORD_ONLY, f"{cls_name}.{name}"
        assert last.default is None, f"{cls_name}.{name}"


class TestOrderAndWire:
    def test_configure_sees_the_sdks_final_headers_and_may_change_them(self):
        seen: dict = {}

        def configure(request: httpx.Request) -> None:
            seen.update(request.headers)
            request.headers["User-Agent"] = "app-override"

        transport = RecordingTransport(httpx.Response(201, json=PROJECT))
        _account(transport).projects.create(
            name="P", request_options=RequestOptions(headers={"Idempotency-Key": "k"}, configure=configure)
        )
        assert seen["authorization"] == "Bearer test-token"
        assert seen["user-agent"].startswith("basecamp-sdk-python/")
        assert seen["content-type"] == "application/json"
        assert seen["idempotency-key"] == "k"  # caller headers precede configure
        assert transport.requests[0].headers["User-Agent"] == "app-override"

    def test_values_never_reach_the_wire(self):
        transport = RecordingTransport(httpx.Response(201, json=PROJECT))
        _account(transport).projects.create(name="P", request_options=RequestOptions(values={"probe": SENTINEL}))
        request = transport.requests[0]
        assert SENTINEL not in str(request.url)
        assert all(SENTINEL not in v for v in request.headers.values())
        assert SENTINEL.encode() not in request.content
        assert json.loads(request.content) == {"name": "P"}

    def test_empty_options_change_nothing(self):
        baseline = RecordingTransport(httpx.Response(200, json=PROJECT))
        _account(baseline).projects.get(project_id=1)
        for empty in (None, RequestOptions(), RequestOptions(values={}, headers={})):
            transport = RecordingTransport(httpx.Response(200, json=PROJECT))
            _account(transport).projects.get(project_id=1, request_options=empty)
            request = transport.requests[0]
            assert REQUEST_OPTIONS_EXTENSION not in request.extensions
            assert request.extensions == baseline.requests[0].extensions
            assert request.headers.multi_items() == baseline.requests[0].headers.multi_items()
            assert str(request.url) == str(baseline.requests[0].url)

    def test_repr_renders_no_value(self):
        options = RequestOptions(values={"k": SENTINEL}, headers={"X-Secret": SENTINEL})
        assert SENTINEL not in repr(options)

    def test_is_immutable(self):
        options = RequestOptions(headers={"X-A": "1"})
        with pytest.raises(AttributeError):
            options._headers = {"Authorization": "x"}  # type: ignore[misc]
        with pytest.raises(TypeError):
            options.headers["Authorization"] = "x"  # type: ignore[index]

    def test_headers_are_snapshotted_at_construction(self):
        headers = {"X-A": "1"}
        options = RequestOptions(headers=headers)
        headers["Authorization"] = "Bearer someone-else"
        assert dict(options.headers) == {"X-A": "1"}


class TestRefusal:
    @pytest.mark.parametrize(
        "name", ["Authorization", "authorization", "USER-AGENT", "User-Agent", "accept", "Content-Type"]
    )
    def test_owned_header_is_refused_before_any_request(self, name):
        transport = RecordingTransport(httpx.Response(200, json=[]))
        account = _account(transport)
        with pytest.raises(UsageError) as exc:
            account.projects.list(request_options=RequestOptions(headers={name: "x"}))
        assert exc.value.code == "usage"
        assert transport.requests == []

    @pytest.mark.parametrize(
        "name",
        [
            "Host",
            "content-length",
            "Transfer-Encoding",
            "connection",
            "Keep-Alive",
            "upgrade",
            "Expect",
            "te",
            "Trailer",
        ],
    )
    def test_transport_header_is_refused_before_any_request(self, name):
        transport = RecordingTransport(httpx.Response(200, json=[]))
        account = _account(transport)
        with pytest.raises(UsageError) as exc:
            account.projects.list(request_options=RequestOptions(headers={name: "x"}))
        assert exc.value.code == "usage"
        assert transport.requests == []

    @pytest.mark.parametrize("value", ["a\r\nX-Injected: 1", "a\nb", "a\rb", "a\x00b"])
    def test_unsafe_value_is_refused(self, value):
        with pytest.raises(UsageError):
            RequestOptions(headers={"X-Request-Tag": value})

    # Values httpx or h11 would refuse inside the send, as a retried network error.
    @pytest.mark.parametrize("value", ["a\x0bb", "a\x0cb", "a\x7fb", " a", "a ", "a\t", "snow \u2603"])
    def test_a_value_the_stack_refuses_is_refused_before_any_request(self, value):
        transport = RecordingTransport(httpx.Response(200, json=[]))
        account = _account(transport)
        with pytest.raises(UsageError) as exc:
            account.projects.list(request_options=RequestOptions(headers={"X-Request-Tag": value}))
        assert exc.value.code == "usage"
        assert transport.requests == []

    @pytest.mark.parametrize("value", ["", "a b\tc", 'W/"etag"'])
    def test_a_value_the_stack_sends_is_accepted(self, value):
        assert dict(RequestOptions(headers={"X-Request-Tag": value}).headers) == {"X-Request-Tag": value}

    @pytest.mark.parametrize("name", ["", "X Tag", "X:Tag", "X-Tag\r\n", "Ünicode"])
    def test_non_token_name_is_refused(self, name):
        with pytest.raises(UsageError):
            RequestOptions(headers={name: "v"})

    def test_a_non_request_options_argument_is_refused_before_any_request(self):
        transport = RecordingTransport(httpx.Response(200, json=[]))
        with pytest.raises(UsageError):
            _account(transport).projects.list(request_options={"headers": {"X": "1"}})  # type: ignore[arg-type]
        assert transport.requests == []

    def test_non_callable_configure_is_refused(self):
        with pytest.raises(UsageError):
            RequestOptions(configure="not callable")  # type: ignore[arg-type]

    def test_async_configure_is_refused(self):
        async def configure(request: httpx.Request) -> None:
            pass

        with pytest.raises(UsageError):
            RequestOptions(configure=configure)  # type: ignore[arg-type]

    def test_callable_instance_with_async_call_is_refused(self):
        class Configure:
            async def __call__(self, request: httpx.Request) -> None:
                pass

        with pytest.raises(UsageError):
            RequestOptions(configure=Configure())  # type: ignore[arg-type]

    def test_callable_instance_with_sync_call_is_accepted(self):
        class Configure:
            def __call__(self, request: httpx.Request) -> None:
                request.headers["X-Configured"] = "yes"

        transport = RecordingTransport(httpx.Response(200, json=PROJECT))
        _account(transport).projects.get(project_id=1, request_options=RequestOptions(configure=Configure()))
        assert transport.requests[0].headers["X-Configured"] == "yes"

    @pytest.mark.parametrize(("first", "second"), [("X-Trace", "x-trace"), ("x-trace", "X-TRACE")])
    def test_names_differing_only_by_case_are_refused_before_any_request(self, first, second):
        transport = RecordingTransport(httpx.Response(200, json=[]))
        with pytest.raises(UsageError) as exc:
            _account(transport).projects.list(request_options=RequestOptions(headers={first: "1", second: "2"}))
        assert exc.value.code == "usage"
        assert transport.requests == []

    @pytest.mark.parametrize(
        "url",
        [
            "https://evil.example/999/projects/1.json",  # host
            "http://3.basecampapi.com/999/projects/1.json",  # scheme
            "https://3.basecampapi.com:8443/999/projects/1.json",  # port
        ],
    )
    def test_configure_that_moves_the_origin_is_refused_and_nothing_is_sent(self, url):
        def configure(request: httpx.Request) -> None:
            request.url = httpx.URL(url)

        transport = RecordingTransport(httpx.Response(200, json=PROJECT))
        with pytest.raises(UsageError) as exc:
            _account(transport).projects.get(project_id=1, request_options=RequestOptions(configure=configure))
        assert exc.value.code == "usage"
        assert transport.requests == []

    def test_configure_that_changes_the_method_is_refused_and_nothing_is_sent(self):
        def configure(request: httpx.Request) -> None:
            request.method = "DELETE"

        transport = RecordingTransport(httpx.Response(200, json=PROJECT))
        with pytest.raises(UsageError) as exc:
            _account(transport).projects.get(project_id=1, request_options=RequestOptions(configure=configure))
        assert exc.value.code == "usage"
        assert "method" in str(exc.value)
        assert transport.requests == []

    def test_configure_that_moves_the_origin_on_a_later_page_is_refused(self):
        def configure(request: httpx.Request) -> None:
            if "page=2" in str(request.url):
                request.url = httpx.URL("https://evil.example/999/projects.json?page=2")

        transport = RecordingTransport(
            httpx.Response(200, json=[PROJECT], headers={"Link": '</999/projects.json?page=2>; rel="next"'}),
            httpx.Response(200, json=[PROJECT]),
        )
        with pytest.raises(UsageError):
            _account(transport).projects.list(request_options=RequestOptions(configure=configure))
        assert len(transport.requests) == 1

    def test_configure_may_change_path_query_and_default_port_spelling(self):
        def configure(request: httpx.Request) -> None:
            request.url = httpx.URL("https://3.basecampapi.com:443/999/projects/2.json?x=1")

        transport = RecordingTransport(httpx.Response(200, json=PROJECT))
        _account(transport).projects.get(project_id=1, request_options=RequestOptions(configure=configure))
        assert transport.requests[0].url.path == "/999/projects/2.json"


class TestAsync:
    @pytest.mark.asyncio
    async def test_every_retry_attempt(self):
        transport = AsyncRecordingTransport(httpx.Response(503), httpx.Response(200, json=[PROJECT]))
        seen: list = []
        options = _options(seen)
        await _async_account(transport).projects.list(request_options=options)
        _assert_carried(transport, options, 2)
        assert seen == transport.requests

    @pytest.mark.asyncio
    async def test_network_error_retry(self):
        transport = AsyncRecordingTransport(httpx.ConnectError("boom"), httpx.Response(200, json=PROJECT))
        options = _options()
        await _async_account(transport).projects.get(project_id=1, request_options=options)
        _assert_carried(transport, options, 2)

    @pytest.mark.asyncio
    async def test_every_page_of_a_walk(self):
        transport = AsyncRecordingTransport(
            httpx.Response(200, json=[PROJECT], headers={"Link": '</999/projects.json?page=2>; rel="next"'}),
            httpx.Response(200, json=[PROJECT]),
        )
        options = _options()
        result = await _async_account(transport).projects.list(request_options=options)
        assert len(result) == 2
        _assert_carried(transport, options, 2)

    @pytest.mark.asyncio
    async def test_refresh_replay_on_a_retried_get(self):
        provider = AsyncRefreshingProvider()
        transport = AsyncRecordingTransport(httpx.Response(401), httpx.Response(200, json=PROJECT))
        options = _options()
        await _async_account(transport, access_token=None, token_provider=provider).projects.get(
            project_id=1, request_options=options
        )
        assert provider.refreshes == 1
        _assert_carried(transport, options, 2)

    @pytest.mark.asyncio
    async def test_refresh_replay_on_a_non_idempotent_mutation(self):
        provider = AsyncRefreshingProvider()
        transport = AsyncRecordingTransport(httpx.Response(401), httpx.Response(201, json=PROJECT))
        options = _options()
        await _async_account(transport, access_token=None, token_provider=provider).projects.create(
            name="P", request_options=options
        )
        assert provider.refreshes == 1
        _assert_carried(transport, options, 2)

    @pytest.mark.asyncio
    async def test_wrapped_walk_every_page(self):
        page = '</999/reports/users/progress/7.json?page=2>; rel="next"'
        transport = AsyncRecordingTransport(
            httpx.Response(200, json={"person": {"id": 7}, "events": [{"id": 1}]}, headers={"Link": page}),
            httpx.Response(200, json={"person": {"id": 7}, "events": [{"id": 2}]}),
        )
        options = _options()
        await _async_account(transport).reports.person_progress(person_id=7, request_options=options)
        _assert_carried(transport, options, 2)

    @pytest.mark.asyncio
    async def test_raw_and_multipart_uploads(self):
        transport = AsyncRecordingTransport(
            httpx.Response(200, json={"attachable_sgid": "s"}), httpx.Response(503), httpx.Response(204)
        )
        options = _options()
        account = _async_account(transport)
        await account.attachments.create(content=b"b", content_type="image/png", name="a.png", request_options=options)
        await account.account.update_account_logo(
            content=b"b", filename="l.png", content_type="image/png", request_options=options
        )
        _assert_carried(transport, options, 3)

    @pytest.mark.asyncio
    async def test_unpaginated_list(self):
        transport = AsyncRecordingTransport(httpx.Response(200, json=[]))
        options = _options()
        await _async_account(transport).pings.list(request_options=options)
        _assert_carried(transport, options, 1)

    @pytest.mark.asyncio
    async def test_owned_header_is_refused_before_any_request(self):
        transport = AsyncRecordingTransport(httpx.Response(200, json=[]))
        with pytest.raises(UsageError):
            await _async_account(transport).projects.list(request_options=RequestOptions(headers={"accept": "x"}))
        assert transport.requests == []

    @pytest.mark.asyncio
    async def test_configure_that_moves_the_origin_is_refused_and_nothing_is_sent(self):
        def configure(request: httpx.Request) -> None:
            request.url = httpx.URL("https://evil.example/999/projects/1.json")

        transport = AsyncRecordingTransport(httpx.Response(200, json=PROJECT))
        with pytest.raises(UsageError):
            await _async_account(transport).projects.get(
                project_id=1, request_options=RequestOptions(configure=configure)
            )
        assert transport.requests == []

    @pytest.mark.asyncio
    async def test_empty_options_change_nothing(self):
        transport = AsyncRecordingTransport(httpx.Response(204))
        await _async_account(transport).projects.trash(project_id=1, request_options=RequestOptions())
        assert REQUEST_OPTIONS_EXTENSION not in transport.requests[0].extensions
