"""The SDK's errors must not carry the credential the request was sent with.

An httpx error holds the request it failed on (``.request``), Authorization
header included, and an error raised inside ``except`` keeps the handled
error as ``__context__`` even under ``raise ... from``. An app that logs or
reports the SDK's error (an error tracker walks the chain) would publish the
token. Each case raises through the real client against a respx stub, then
walks everything reachable from the raised error: str, repr, the formatted
traceback text, ``__cause__``, ``__context__``, ``args`` and every attribute,
recursively. Traceback frames are not walked: their locals are any Python
exception's, and the SDK keeps none of them.
"""

from __future__ import annotations

import asyncio
import http.server
import threading
import traceback
import types

import httpx
import pytest
import respx

from basecamp import Client
from basecamp._async_http import AsyncHttpClient
from basecamp._http import HttpClient
from basecamp.async_auth import AsyncBearerAuth, AsyncStaticTokenProvider
from basecamp.auth import BearerAuth, StaticTokenProvider
from basecamp.config import Config
from basecamp.errors import BasecampError, NetworkError
from basecamp.hooks import BasecampHooks

# Low-entropy on purpose: a sentinel, and a secret scanner flags a
# random-looking literal assigned to a name like TOKEN.
TOKEN = "bearerbearerbearerbearer"
URL = "https://3.basecampapi.com/thing"
CONFIG = Config(base_url="https://3.basecampapi.com", max_retries=1, base_delay=0.001, max_jitter=0.0)

_OPAQUE = (
    type,
    types.ModuleType,
    types.FunctionType,
    types.BuiltinFunctionType,
    types.MethodType,
    types.TracebackType,
    types.FrameType,
    types.CodeType,
)


def leaks(root: object) -> list[str]:
    found: list[str] = []
    seen: set[int] = set()
    stack: list[tuple[object, str]] = [(root, "error")]
    while stack:
        obj, path = stack.pop()
        if obj is None or isinstance(obj, (bool, int, float, *_OPAQUE)) or id(obj) in seen:
            continue
        seen.add(id(obj))
        if isinstance(obj, (str, bytes, bytearray)):
            data = obj.encode() if isinstance(obj, str) else bytes(obj)
            if TOKEN.encode() in data:
                found.append(path)
            continue
        if isinstance(obj, BaseException):
            stack += [
                (str(obj), f"{path}.str"),
                (repr(obj), f"{path}.repr"),
                ("".join(traceback.format_exception(obj)), f"{path}.format_exception"),
                (obj.__cause__, f"{path}.__cause__"),
                (obj.__context__, f"{path}.__context__"),
                (obj.args, f"{path}.args"),
            ]
        if isinstance(obj, dict):
            stack += [(k, f"{path}{{key}}") for k in obj] + [(v, f"{path}[{k!r}]") for k, v in obj.items()]
        elif isinstance(obj, (list, tuple, set, frozenset)):
            stack += [(v, f"{path}[{i}]") for i, v in enumerate(obj)]
        if hasattr(obj, "__dict__"):
            stack += [(v, f"{path}.{k}") for k, v in vars(obj).items()]
    return found


def refused(request: httpx.Request) -> httpx.Response:
    # What httpx's transports raise: the error carries the request.
    raise httpx.ConnectError("refused", request=request)


def sync_http() -> HttpClient:
    return HttpClient(CONFIG, BearerAuth(StaticTokenProvider(TOKEN)), BasecampHooks())


def async_http() -> AsyncHttpClient:
    return AsyncHttpClient(CONFIG, AsyncBearerAuth(AsyncStaticTokenProvider(TOKEN)), BasecampHooks())


@respx.mock
def test_the_walk_finds_the_token_in_an_httpx_error():
    respx.get(URL).mock(side_effect=refused)
    with pytest.raises(httpx.ConnectError) as excinfo:
        httpx.get(URL, headers={"Authorization": f"Bearer {TOKEN}"})
    assert leaks(excinfo.value)


@respx.mock
@pytest.mark.parametrize("status", [400, 401, 403, 404, 422, 429, 500])
def test_status_errors(status):
    respx.get(URL).mock(return_value=httpx.Response(status, json={}))
    respx.post(URL).mock(return_value=httpx.Response(status, json={}))
    with pytest.raises(BasecampError) as excinfo:
        sync_http().get("/thing")
    assert leaks(excinfo.value) == []
    with pytest.raises(BasecampError) as excinfo:
        sync_http().post("/thing", json_body={"a": 1})
    assert leaks(excinfo.value) == []


@respx.mock
def test_same_origin_redirect():
    # httpx builds next_request, Authorization included, for a same-origin
    # redirect even when it does not follow it.
    respx.get(URL).mock(return_value=httpx.Response(302, headers={"Location": "/elsewhere"}))
    with pytest.raises(BasecampError) as excinfo:
        sync_http().get("/thing")
    assert leaks(excinfo.value) == []


def test_status_errors_through_a_pooled_transport():
    # respx stands in for the transport; a real one's response stream keeps
    # the request it pooled the connection for.
    class NotFound(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(404)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", "2")
            self.end_headers()
            self.wfile.write(b"{}")

        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), NotFound)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        config = Config(base_url=f"http://localhost:{server.server_port}", max_retries=1)
        with pytest.raises(BasecampError) as excinfo:
            HttpClient(config, BearerAuth(StaticTokenProvider(TOKEN)), BasecampHooks()).get("/thing")
        assert leaks(excinfo.value) == []
        assert excinfo.value._basecamp_response.content == b"{}"

        async def fetch():
            client = AsyncHttpClient(config, AsyncBearerAuth(AsyncStaticTokenProvider(TOKEN)), BasecampHooks())
            await client.get("/thing")

        with pytest.raises(BasecampError) as excinfo:
            asyncio.run(fetch())
        assert leaks(excinfo.value) == []
    finally:
        server.shutdown()
        server.server_close()


@respx.mock
def test_transport_failures():
    respx.get(URL).mock(side_effect=refused)
    respx.post(URL).mock(side_effect=refused)
    for call in (
        lambda: sync_http().get("/thing"),
        lambda: sync_http().post("/thing", json_body={"a": 1}),
        lambda: sync_http().post_raw("/thing", content=b"bytes", content_type="application/octet-stream"),
    ):
        with pytest.raises(NetworkError) as excinfo:
            call()
        assert leaks(excinfo.value) == []
        assert isinstance(excinfo.value.cause, httpx.ConnectError), "the cause keeps its class"
        assert str(excinfo.value.cause) == "refused", "and its message"
        assert excinfo.value.__context__ is None


@pytest.mark.asyncio
@respx.mock
async def test_async_status_and_transport_failures():
    respx.get(URL).mock(return_value=httpx.Response(404, json={}))
    with pytest.raises(BasecampError) as excinfo:
        await async_http().get("/thing")
    assert leaks(excinfo.value) == []
    respx.get(URL).mock(side_effect=refused)
    with pytest.raises(NetworkError) as excinfo:
        await async_http().get("/thing")
    assert leaks(excinfo.value) == []
    assert isinstance(excinfo.value.cause, httpx.ConnectError)


@respx.mock
def test_default_executor_status_and_transport_failures():
    projects = "https://3.basecampapi.com/999/projects/1.json"
    respx.get(projects).mock(return_value=httpx.Response(404, json={}))
    client = Client(access_token=TOKEN, config=CONFIG).for_account("999")
    with pytest.raises(BasecampError) as excinfo:
        client.projects.get(project_id=1)
    assert leaks(excinfo.value) == []
    respx.get(projects).mock(side_effect=refused)
    with pytest.raises(NetworkError) as excinfo:
        client.projects.get(project_id=1)
    assert leaks(excinfo.value) == []


def test_an_app_executor_s_httpx_error_is_the_app_s():
    # SPEC section 13: an app executor's own errors reach the caller unchanged,
    # and are the app's to scrub; the SDK neither wraps nor re-renders them.
    raised = httpx.ConnectError("refused", request=httpx.Request("GET", URL, headers={"Authorization": TOKEN}))

    class Executor:
        def execute(self, request):
            raise raised

    client = Client(executor=Executor(), config=CONFIG).for_account("999")
    with pytest.raises(httpx.ConnectError) as excinfo:
        client.projects.get(project_id=1)
    assert excinfo.value is raised
    # The walk sees the token on the app's own error, so its empty result
    # below, for the default executor, is not a blind spot.
    assert leaks(raised) != []



def test_an_app_wrapping_the_default_executor_still_gets_the_scrubbed_network_error():
    # SPEC sections 9 and 13: only the app's own errors pass through unchanged.
    # A transport failure inside the SDK's DefaultExecutor, even when an app
    # executor wraps it, is the SDK's NetworkError, with no credential reachable.
    from basecamp import DefaultExecutor

    def refuse(request):
        raise httpx.ConnectError("refused", request=request)

    inner = DefaultExecutor(access_token=TOKEN, config=CONFIG, transport=httpx.MockTransport(refuse))

    class Wrapping:
        def execute(self, request):
            return inner.execute(request)

    client = Client(executor=Wrapping(), config=CONFIG).for_account("999")
    with pytest.raises(NetworkError) as excinfo:
        client.projects.get(project_id=1)
    assert leaks(excinfo.value) == []
