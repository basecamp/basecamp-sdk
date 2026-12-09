"""SPEC section 14 "Hop Transports": hop 2 is bounded where no bytes move, not as a whole.

Over real loopback sockets and the httpx client the SDK builds for the signed
URL, with no transport of the caller's, so what is pinned is the default path:

- a storage host that reads the request and never answers fails within about
  ``Config.timeout``, as the SDK's NetworkError, rendering no part of the
  signed URL;
- a body that keeps arriving, each chunk well inside ``Config.timeout``,
  completes even though the whole transfer takes several times longer: the
  bound is on waiting (httpx's per-operation read timeout), not on the download.
"""

from __future__ import annotations

import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from basecamp import AsyncClient, Client, Config
from basecamp.errors import NetworkError

BOUND = 0.5
CHUNKS = 12
CHUNK = b"x" * 1024


class _Server:
    def __init__(self, respond):
        self.requests = 0
        self.release = threading.Event()
        server = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def do_GET(self):  # noqa: N802
                server.requests += 1
                respond(server, self)

            def log_message(self, *args):
                pass

        self.httpd = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.httpd.daemon_threads = True
        self.thread = threading.Thread(target=self.httpd.serve_forever, daemon=True)

    @property
    def base(self):
        return f"http://127.0.0.1:{self.httpd.server_address[1]}"

    def __enter__(self):
        self.thread.start()
        return self

    def __exit__(self, *exc):
        self.release.set()
        self.httpd.shutdown()
        self.httpd.server_close()


def _silent(server, handler):
    # The request line and headers are read; no answer comes until teardown.
    server.release.wait(timeout=30)


def _dribble(server, handler):
    handler.send_response(200)
    handler.send_header("Content-Type", "application/octet-stream")
    handler.send_header("Content-Length", str(len(CHUNK) * CHUNKS))
    handler.end_headers()
    handler.wfile.flush()
    for _ in range(CHUNKS):
        time.sleep(BOUND / 4)
        handler.wfile.write(CHUNK)
        handler.wfile.flush()


def _redirect_to(storage):
    def respond(server, handler):
        handler.send_response(302)
        handler.send_header("Location", f"{storage.base}/blob/file.bin?X-Amz-Signature=SECRET")
        handler.send_header("Content-Length", "0")
        handler.end_headers()

    return respond


@pytest.fixture
def silent():
    with _Server(_silent) as storage, _Server(_redirect_to(storage)) as api:
        yield api, storage


@pytest.fixture
def dribbling():
    with _Server(_dribble) as storage, _Server(_redirect_to(storage)) as api:
        yield api, storage


def _config(api):
    return Config(base_url=api.base, timeout=BOUND)


def _raw(api):
    return f"{api.base}/999/buckets/1/uploads/2/download/file.bin"


def _assert_silent_failure(info, elapsed, storage):
    assert storage.requests == 1
    assert elapsed >= BOUND * 0.9
    assert elapsed < BOUND * 10
    error = info.value
    assert error.code == "network"
    assert error.__cause__ is None and error.__context__ is None
    rendered = "\n".join([str(error), repr(error)])
    assert "SECRET" not in rendered
    assert "/blob/" not in rendered


def _assert_complete(result, elapsed, storage):
    assert storage.requests == 1
    assert result.body == CHUNK * CHUNKS
    assert result.content_length == len(CHUNK) * CHUNKS
    # What separates a bound on waiting from a cap on the whole request.
    assert elapsed > BOUND * 2.5


def test_a_storage_host_that_never_answers_fails_within_the_bound(silent):
    api, storage = silent
    client = Client(access_token="tok", config=_config(api))
    started = time.monotonic()
    with pytest.raises(NetworkError) as info:
        client.for_account("999").download_url(_raw(api))
    _assert_silent_failure(info, time.monotonic() - started, storage)


def test_a_body_arriving_inside_the_bound_completes_past_it(dribbling):
    api, storage = dribbling
    client = Client(access_token="tok", config=_config(api))
    started = time.monotonic()
    result = client.for_account("999").download_url(_raw(api))
    _assert_complete(result, time.monotonic() - started, storage)


@pytest.mark.asyncio
async def test_async_a_storage_host_that_never_answers_fails_within_the_bound(silent):
    api, storage = silent
    client = AsyncClient(access_token="tok", config=_config(api))
    started = time.monotonic()
    with pytest.raises(NetworkError) as info:
        await client.for_account("999").download_url(_raw(api))
    _assert_silent_failure(info, time.monotonic() - started, storage)


@pytest.mark.asyncio
async def test_async_a_body_arriving_inside_the_bound_completes_past_it(dribbling):
    api, storage = dribbling
    client = AsyncClient(access_token="tok", config=_config(api))
    started = time.monotonic()
    result = await client.for_account("999").download_url(_raw(api))
    _assert_complete(result, time.monotonic() - started, storage)
