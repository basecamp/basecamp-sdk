"""A credential the transport cannot send must not reach the error.

h11 refuses a header value it cannot carry with a LocalProtocolError that
quotes the whole value ("Illegal header value b'Bearer x\\n…'"), and the SDK
copied that message into its NetworkError and kept the error as its cause;
httpx's own encoding refuses a non-ASCII value with a UnicodeEncodeError whose
``object`` holds it. So a token or a strategy's cookie read with a stray line
break, a non-ASCII character or trailing whitespace reached the caller and the
hooks whole. The SDK refuses it first, as an auth error that names no value,
keeps no cause and sends nothing (SPEC §12, "The secrets are a closed set").
The server below is a real loopback listener, so the transport is the real one.
"""

from __future__ import annotations

import asyncio
import http.server
import threading
import traceback
from collections.abc import Iterator

import pytest

from basecamp import AsyncClient, Client
from basecamp.config import Config
from basecamp.errors import AuthError
from basecamp.hooks import BasecampHooks

SECRET = "SECRETVALUE"
MESSAGE = "auth strategy set a header that is not a valid header value"

REFUSED = {
    "LF": f"x\n{SECRET}",
    "CR": f"x\r{SECRET}",
    "NUL": f"x\0{SECRET}",
    "non-ASCII": f"x\u00e9{SECRET}",
    "trailing space": f"{SECRET} ",
    "trailing tab": f"{SECRET}\t",
}


class _Server:
    def __init__(self) -> None:
        self.requests = 0
        server = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self) -> None:  # noqa: N802
                server.requests += 1
                body = b"[]"
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *args: object) -> None:
                pass

        self.httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.url = f"http://127.0.0.1:{self.httpd.server_address[1]}"
        threading.Thread(target=self.httpd.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True).start()


@pytest.fixture
def server() -> Iterator[_Server]:
    s = _Server()
    yield s
    s.httpd.shutdown()
    s.httpd.server_close()


def config(server: _Server) -> Config:
    return Config(base_url=server.url, max_retries=2, base_delay=0.001, max_jitter=0.0)


def renderings(error: BaseException | None) -> str:
    parts: list[str] = []
    seen: set[int] = set()
    while error is not None and id(error) not in seen:
        seen.add(id(error))
        parts += [str(error), repr(error), "".join(traceback.format_exception(error)), repr(vars(error))]
        parts += [repr(a) for a in error.args]
        error = error.__cause__ or error.__context__
    return "\n".join(parts)


def assert_refused(error: BaseException) -> None:
    assert isinstance(error, AuthError), repr(error)
    assert str(error) == MESSAGE or error.args[0] == MESSAGE
    assert error.http_status is None, "nothing was sent, so there is no status to report"
    assert error.__cause__ is None and error.__context__ is None, "the refusal keeps no cause"
    assert SECRET not in renderings(error)


class Recorder(BasecampHooks):
    def __init__(self) -> None:
        self.seen: list[BaseException | None] = []

    def on_request_end(self, info, result) -> None:  # type: ignore[no-untyped-def]
        self.seen.append(result.error)

    def on_operation_end(self, info, result) -> None:  # type: ignore[no-untyped-def]
        self.seen.append(result.error)


class CookieAuth:
    def __init__(self, value: str) -> None:
        self.value = value

    def authenticate(self, headers: dict[str, str]) -> None:
        headers["Cookie"] = self.value


class AsyncCookieAuth(CookieAuth):
    async def authenticate(self, headers: dict[str, str]) -> None:  # type: ignore[override]
        headers["Cookie"] = self.value


class Refreshable:
    def __init__(self, token: str) -> None:
        self.token = token
        self.refreshes = 0

    def access_token(self) -> str:
        return self.token

    def refresh(self) -> bool:
        self.refreshes += 1
        return True

    @property
    def refreshable(self) -> bool:
        return True


@pytest.mark.parametrize("value", list(REFUSED.values()), ids=list(REFUSED))
def test_a_bearer_token_the_transport_refuses_is_refused_without_its_value(server: _Server, value: str) -> None:
    hooks = Recorder()
    client = Client(config=config(server), access_token=value, hooks=hooks)
    with pytest.raises(BaseException) as raised:
        client.for_account("999").projects.list()
    assert_refused(raised.value)
    for seen in hooks.seen:
        assert SECRET not in renderings(seen)
    assert server.requests == 0


@pytest.mark.parametrize("value", list(REFUSED.values()), ids=list(REFUSED))
def test_a_cookie_the_transport_refuses_is_refused_without_its_value(server: _Server, value: str) -> None:
    client = Client(config=config(server), auth=CookieAuth(f"session={value}"))
    with pytest.raises(BaseException) as raised:
        client.for_account("999").projects.list()
    assert_refused(raised.value)
    assert server.requests == 0


@pytest.mark.parametrize("value", list(REFUSED.values()), ids=list(REFUSED))
def test_async_refuses_it_too(server: _Server, value: str) -> None:
    async def run() -> None:
        for client in (
            AsyncClient(config=config(server), access_token=value, hooks=Recorder()),
            AsyncClient(config=config(server), auth=AsyncCookieAuth(f"session={value}")),
        ):
            with pytest.raises(BaseException) as raised:
                await client.for_account("999").projects.list()
            assert_refused(raised.value)

    asyncio.run(run())
    assert server.requests == 0


def test_a_refused_token_is_not_refreshed_and_replayed(server: _Server) -> None:
    provider = Refreshable(f"x\n{SECRET}")
    client = Client(config=config(server), token_provider=provider)
    with pytest.raises(BaseException) as raised:
        client.for_account("999").projects.list()
    assert_refused(raised.value)
    assert provider.refreshes == 0
    assert server.requests == 0


def test_a_providers_own_failure_passes_through(server: _Server) -> None:
    class Failing(Refreshable):
        def access_token(self) -> str:
            raise UnicodeEncodeError("ascii", "x", 0, 1, "provider failed")

    client = Client(config=config(server), token_provider=Failing(""))
    with pytest.raises(UnicodeEncodeError, match="provider failed"):
        client.for_account("999").projects.list()


def test_a_sendable_token_is_sent(server: _Server) -> None:
    client = Client(config=config(server), access_token="abc def")
    assert list(client.for_account("999").projects.list()) == []
    assert server.requests == 1
