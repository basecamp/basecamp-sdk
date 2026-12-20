"""Executor conformance (SPEC section 13, "Request Executor").

A test-framework-free suite an app runs against its own request executor,
without this repository::

    from basecamp.testing import run_executor_conformance

    report = run_executor_conformance(MyExecutor())
    assert report.passed, str(report)

``run_executor_conformance_async`` is the twin for an executor given to
``AsyncClient``. Each starts a loopback HTTP server, runs the SPEC's cases
through the executor (and through a client built on it, for the mapping
cases), and returns an :class:`ExecutorConformanceReport`.

Sync Python has no per-call cancellation, so the sync suite reports the
``cancellation`` case as not applicable; the async suite runs it.

``late-304`` holds one read's 304 while a second read of the same URL runs, so
each suite sends them concurrently: the sync suite from two threads, the async
suite as two tasks. An executor that stores nothing, sends no validator, or
doesn't let the second read past the held one passes it.

``errors-pass-through`` checks the SDK side of the seam: it builds a client on
the suite's own executor, which raises an error of a type private to the suite,
and passes only when the call surfaces that same instance, unwrapped. The
executor under test is not called by it.

``read-your-writes`` writes, then reads through one client: the read must carry
the write's ``Fresh-After`` token, so the executor has to return the write's
response headers, and its stale answer must not be stored, so a cache-only read
after it is a miss.

``fresh-after-store`` executes six GETs of one URL directly: a store must send a
GET carrying ``Fresh-After`` to the origin, revalidating it and storing its
2xx, and must never keep ``Freshness`` or ``Fresh-After`` or carry a stored one
into a 304's answer. An executor with no store passes by missing its
cache-only reads.
"""

from __future__ import annotations

import asyncio
import contextlib
import dataclasses
import hashlib
import json
import selectors
import socket
import threading
import time
import uuid
from collections.abc import Callable, Generator, Iterator
from dataclasses import dataclass, field
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import urljoin, urlsplit

from basecamp._executor_http import _DOWNLOAD_INFO, retry_policy_for
from basecamp.async_client import AsyncClient
from basecamp.client import Client
from basecamp.config import Config
from basecamp.errors import BasecampError
from basecamp.executor import (
    ExecutorCacheMiss,
    ExecutorRequest,
    ExecutorResponse,
    RequestBody,
    supports_upload_progress,
)
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions

PASSED = "passed"
FAILED = "failed"
NOT_APPLICABLE = "not_applicable"

CASES = (
    "sends-as-given",
    "statuses-pass-through",
    "non-idempotent-once",
    "write-redirect-not-followed",
    "cache-miss",
    "revalidation",
    "error-keeps-stored",
    "redirected-read-whole",
    "streaming-body",
    "cancellation",
    "read-your-writes",
    "fresh-after-store",
    "late-304",
    "errors-pass-through",
)

#: The statuses statuses-pass-through sends, and the code a client maps each to.
STATUS_CODES = {
    304: "api_error",
    401: "auth_required",
    403: "forbidden",
    404: "not_found",
    422: "validation",
    429: "rate_limit",
    500: "api_error",
    503: "api_error",
}

_ACCOUNT = "1"
_CACHE_PROJECT = 7
#: How long cancellation waits for the held request to reach the server.
_HOLD_WAIT_S = 10.0
#: How long cancellation waits, once the call has ended, for the server to see
#: every held exchange closed.
_CLOSE_WAIT_S = 5.0
_CACHE_PATH = f"/{_ACCOUNT}/projects/{_CACHE_PROJECT}.json"
_HOLD_PROJECT = 10
#: The resource error-keeps-stored reads: 200 with ETag "v9" until the suite
#: turns its failure on.
_STORED_PROJECT = 9
_STORED_ETAG = '"v9"'
_STORED_NAME = "Stored"
_STORED_BODY = (
    b'{"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", '
    b'"updated_at": "2025-01-01T00:00:00Z", "name": "Stored", '
    b'"url": "https://3.basecampapi.com/1/projects/9.json", '
    b'"app_url": "https://3.basecamp.com/1/projects/9"}'
)
_STORED_PATH = f"/{_ACCOUNT}/projects/{_STORED_PROJECT}.json"
#: The 5xx statuses error-keeps-stored answers the stored resource's reads with.
_FAILING_STATUSES = (503, 500)
#: The account (and project id) of write-redirect-not-followed's client call,
#: a project update answered 302.
_WRITE_REDIRECT_ACCOUNT = 302
_WRITE_REDIRECT_CLIENT_PATH = f"/{_WRITE_REDIRECT_ACCOUNT}/projects/{_WRITE_REDIRECT_ACCOUNT}.json"
#: The direct writes write-redirect-not-followed sends, and the 3xx each is answered with.
_WRITE_REDIRECTS = (("PUT", "/write-redirect/put", 302), ("POST", "/write-redirect/post", 307))
#: Where every write redirect points; it answers anything, so a followed hop succeeds and is counted.
_LANDED_PATH = "/write-redirect/landed"
_DOWNLOAD_PATH = "/download/hop1"
_DOWNLOAD_FILE_PATH = "/download/file"
#: The signed-style query hop 1's redirect carries; the file is served only with it.
_DOWNLOAD_FILE_QUERY = "sig=conformance"
_DOWNLOAD_FILE_LOCATION = f"{_DOWNLOAD_FILE_PATH}?{_DOWNLOAD_FILE_QUERY}"
#: The file the download's redirect leads to: never empty, so an empty body is never the file.
_DOWNLOAD_FILE = b"conformance download file"
#: The project revalidation reads: 200 with ETag "v1", 304 to If-None-Match "v1".
_ETAG_PROJECT = 8
_ETAG = '"v1"'
_ETAG_BODY = b'{"id": 8, "name": "revalidated"}'
#: The second resource revalidation executes directly, routed as _ETAG_PROJECT is.
_PROBE_PROJECT = 11
_PROBE_ETAG = '"p1"'
_PROBE_BODY = b'{"id": 11, "name": "probed"}'
_PROBE_PATH = f"/{_ACCOUNT}/projects/{_PROBE_PROJECT}.json"
#: read-your-writes (SPEC section 13 "Read-Your-Writes Tokens"): a project no
#: other case reads. Its update is answered with a token; its read is answered
#: stale, private and no-store; a cache-only read of it reaches the server
#: only when the executor stored nothing.
_RYW_PROJECT = 12
_RYW_PATH = f"/{_ACCOUNT}/projects/{_RYW_PROJECT}.json"
_RYW_TOKEN = "v1.conformance-ryw"  # noqa: S105 - a Fresh-After token, not a credential
_RYW_NAME = "Stale replica"
_RYW_BODY = (
    b'{"id": 12, "status": "active", "created_at": "2025-01-01T00:00:00Z", '
    b'"updated_at": "2025-01-01T00:00:00Z", "name": "Stale replica", '
    b'"url": "https://3.basecampapi.com/1/projects/12.json", '
    b'"app_url": "https://3.basecamp.com/1/projects/12"}'
)
_ETAGGED = {
    _ETAG_PROJECT: (_ETAG, _ETAG_BODY),
    _PROBE_PROJECT: (_PROBE_ETAG, _PROBE_BODY),
    _STORED_PROJECT: (_STORED_ETAG, _STORED_BODY),
}
_STREAM_LENGTH = 1 << 20
_STREAM_CHUNK = 16 * 1024
_ECHO_BODY = b"conformance-response-\x00\xff"
#: The URL late-304 reads (Python has no page walks, so only the half outside one).
_LATE_PATH = "/late-304/plain.json"
#: How long late-304 waits for a read to reach the server or come back before it stops waiting.
_LATE_WAIT_S = 5.0
#: How long the server holds late-304's reply at most, released or not.
_LATE_HOLD_S = 30.0
#: fresh-after-store (SPEC section 13 "Reads that carry Fresh-After"): a URL no
#: other case reads, fresh for an hour, and the token its tokened reads carry.
_FAS_PATH = "/fresh-after-store/plain.json"
_FAS_CACHE_CONTROL = "private, max-age=3600"
_FAS_TOKEN = "v1.conformance-fas"  # noqa: S105 - a Fresh-After token, not a credential


@dataclass(frozen=True)
class CaseResult:
    name: str
    status: str
    detail: str = ""

    @property
    def passed(self) -> bool:
        return self.status == PASSED


@dataclass(frozen=True)
class ExecutorConformanceReport:
    cases: tuple[CaseResult, ...]

    @property
    def passed(self) -> bool:
        """Every applicable case passed."""
        return all(c.status != FAILED for c in self.cases)

    @property
    def failures(self) -> tuple[CaseResult, ...]:
        return tuple(c for c in self.cases if c.status == FAILED)

    def case(self, name: str) -> CaseResult:
        for c in self.cases:
            if c.name == name:
                return c
        raise KeyError(name)

    def __str__(self) -> str:
        lines = []
        for c in self.cases:
            lines.append(f"{c.status:>14}  {c.name}" + (f": {c.detail}" if c.detail else ""))
        return "\n".join(lines)


class _Failed(Exception):  # noqa: N818
    pass


def _check(condition: bool, message: str) -> None:
    if not condition:
        raise _Failed(message)


# -- the loopback server ------------------------------------------------------


@dataclass
class _State:
    lock: threading.Lock = field(default_factory=threading.Lock)
    hits: dict[str, int] = field(default_factory=dict)
    #: Each request's If-None-Match (or None), per path, in arrival order.
    validators: dict[str, list[str | None]] = field(default_factory=dict)
    seen: dict[str, dict[str, Any]] = field(default_factory=dict)
    #: Per path, how many requests arrived without only-if-cached.
    bare: dict[str, int] = field(default_factory=dict)
    release: threading.Event = field(default_factory=threading.Event)
    held: threading.Event = field(default_factory=threading.Event)
    #: Held exchanges that arrived and, of those, the ones the client closed
    #: while the server still held the reply.
    held_arrived: int = 0
    held_closed: int = 0
    #: The status every read of error-keeps-stored's resource is answered
    #: with, or None while it answers 200.
    failing_status: int | None = None
    #: read-your-writes: every Fresh-After line each read of its project carried.
    ryw_reads: list[list[str]] = field(default_factory=list)
    #: late-304: the version the server answers with, whether the next read
    #: carrying version 1's ETag is held, and its own hold: cancellation
    #: leaves ``release`` set.
    late_version: int = 1
    late_hold_next: bool = False
    late_held: threading.Event = field(default_factory=threading.Event)
    late_release: threading.Event = field(default_factory=threading.Event)

    #: fresh-after-store: the version the server answers with, and whether a
    #: 200 carries Freshness: fresh and a Fresh-After token (step 4's alone).
    fas_version: int = 1
    fas_claims: bool = False

    def fas_set(self, version: int, *, claims: bool) -> None:
        with self.lock:
            self.fas_version = version
            self.fas_claims = claims

    def late_reset(self) -> None:
        with self.lock:
            self.late_version = 1
            self.late_hold_next = False
        self.late_held.clear()
        self.late_release.clear()

    def late_arm(self, armed: bool) -> None:
        with self.lock:
            self.late_hold_next = armed

    def late_answer(self, version: int) -> None:
        with self.lock:
            self.late_version = version

    def hit(self, path: str, if_none_match: str | None = None, *, only_if_cached: bool = False) -> None:
        with self.lock:
            self.hits[path] = self.hits.get(path, 0) + 1
            self.validators.setdefault(path, []).append(if_none_match)
            if not only_if_cached:
                self.bare[path] = self.bare.get(path, 0) + 1

    def bare_count(self, path: str) -> int:
        with self.lock:
            return self.bare.get(path, 0)

    def all_held_closed(self, timeout: float) -> bool:
        """Whether every held exchange that arrived is closed within timeout seconds."""
        deadline = time.monotonic() + timeout
        while True:
            with self.lock:
                if self.held_closed >= self.held_arrived:
                    return True
            if time.monotonic() >= deadline:
                return False
            time.sleep(0.01)

    def count(self, path: str) -> int:
        with self.lock:
            return self.hits.get(path, 0)

    def sent(self, path: str) -> list[str | None]:
        with self.lock:
            return list(self.validators.get(path, []))


def _handler(state: _State) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
            pass

        def _read_body(self) -> bytes:
            if "chunked" in (self.headers.get("Transfer-Encoding") or "").lower():
                parts: list[bytes] = []
                while True:
                    size_line = self.rfile.readline().split(b";", 1)[0].strip()
                    size = int(size_line or b"0", 16)
                    if size == 0:
                        while self.rfile.readline() not in (b"\r\n", b"\n", b""):
                            pass
                        return b"".join(parts)
                    parts.append(self.rfile.read(size))
                    self.rfile.readline()
            length = int(self.headers.get("Content-Length") or 0)
            return self.rfile.read(length) if length else b""

        def _reply(self, status: int, body: bytes = b"", headers: dict[str, str] | None = None) -> None:
            self.send_response(status)
            for name, value in (headers or {}).items():
                self.send_header(name, value)
            if status != 304:
                self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if body and status != 304:
                self.wfile.write(body)

        def _handle(self) -> None:
            body = self._read_body()
            path = self.path.split("?", 1)[0]
            # Repeated lines combine with commas (RFC 9110 §5.3), so a
            # directive on any Cache-Control line counts.
            cache_control = ",".join(self.headers.get_all("Cache-Control") or []).lower()
            only_if_cached = "only-if-cached" in [d.split("=", 1)[0].strip() for d in cache_control.split(",")]
            state.hit(path, self.headers.get("If-None-Match"), only_if_cached=only_if_cached)
            if only_if_cached:
                # An origin has nothing cached: RFC 9111's answer for a miss.
                self._reply(504, b"")
                return
            if path == _RYW_PATH:
                if self.command == "GET":
                    with state.lock:
                        state.ryw_reads.append(list(self.headers.get_all("Fresh-After") or []))
                    self._reply(
                        200,
                        _RYW_BODY,
                        {
                            "Content-Type": "application/json",
                            "ETag": '"ryw1"',
                            "Freshness": "stale",
                            "Cache-Control": "private, no-store",
                        },
                    )
                else:
                    self._reply(200, _RYW_BODY, {"Content-Type": "application/json", "Fresh-After": _RYW_TOKEN})
                return
            # write-redirect-not-followed: every write here is answered with a
            # same-origin redirect to _LANDED_PATH, which answers anything (so a
            # followed hop succeeds, and is counted there).
            if path in ("/write-redirect/put", _WRITE_REDIRECT_CLIENT_PATH):
                self._reply(302, b"", {"Location": _LANDED_PATH, "X-Request-Id": "req-302"})
                return
            if path == "/write-redirect/post":
                self._reply(307, b"", {"Location": _LANDED_PATH, "X-Request-Id": "req-307"})
                return
            if path == _LANDED_PATH:
                self._reply(200, _STORED_BODY, {"Content-Type": "application/json"})
                return
            # redirected-read-whole: a download's hop 1, answered with a
            # long-lived 302 and no body, to the file on the same origin.
            if path == _DOWNLOAD_PATH:
                self._reply(302, b"", {"Location": _DOWNLOAD_FILE_LOCATION, "Cache-Control": "max-age=31536000"})
                return
            if path == _DOWNLOAD_FILE_PATH and self.path.partition("?")[2] == _DOWNLOAD_FILE_QUERY:
                self._reply(
                    200,
                    _DOWNLOAD_FILE,
                    {
                        "Content-Type": "application/octet-stream",
                        "Cache-Control": "max-age=31536000",
                        "ETag": '"vfile"',
                    },
                )
                return
            # error-keeps-stored: once the suite says so, every read of the
            # stored resource that reaches the server is a 5xx, conditional or not.
            failing = state.failing_status
            if path == _STORED_PATH and failing is not None:
                self._status_reply(failing)
                return
            if path == "/sends":
                with state.lock:
                    state.seen["sends"] = {
                        "method": self.command,
                        "target": self.path,
                        "headers": [(k, v) for k, v in self.headers.items()],
                        "body": body,
                    }
                self._reply(201, _ECHO_BODY, {"Content-Type": "application/octet-stream", "X-Conformance-Echo": "echo"})
                return
            if path == "/stream":
                digest = hashlib.sha256(body).hexdigest()
                self._reply(
                    200,
                    f'{{"length": {len(body)}, "sha256": "{digest}"}}'.encode(),
                    {"Content-Type": "application/json"},
                )
                return
            if path == _LATE_PATH:
                self._late_reply()
                return
            if path == _FAS_PATH:
                self._fas_reply()
                return
            if path.startswith("/once/"):
                self._reply(503, b'{"error": "unavailable"}', {"Content-Type": "application/json"})
                return
            code = _status_for(path)
            if code in _ETAGGED:
                etag, payload = _ETAGGED[code]
                if etag in (self.headers.get("If-None-Match") or ""):
                    self._reply(304, b"", {"ETag": etag})
                else:
                    headers = {"Content-Type": "application/json", "ETag": etag}
                    if code == _STORED_PROJECT:
                        # Fresh for an hour, so an HTTP-cache-style executor
                        # answers only-if-cached from it.
                        headers["Cache-Control"] = "max-age=3600"
                    self._reply(200, payload, headers)
                return
            if code == _HOLD_PROJECT:
                with state.lock:
                    state.held_arrived += 1
                state.held.set()
                if self._held_until_closed():
                    with state.lock:
                        state.held_closed += 1
                    self.close_connection = True
                    return
                self._reply(200, b'{"id": 9, "name": "held"}', {"Content-Type": "application/json"})
                return
            if code in STATUS_CODES:
                self._status_reply(code)
                return
            self._reply(404, b'{"error": "no such conformance route"}', {"Content-Type": "application/json"})

        def _late_reply(self) -> None:
            """late-304: the read carrying version 1's ETag while armed is held
            until released, then answered with a bare 304 for version 1; any
            other is answered 304 to the current version's ETag, else 200."""
            validator = (self.headers.get("If-None-Match") or "").strip()
            with state.lock:
                hold = state.late_hold_next and validator == _late_etag(1)
                if hold:
                    state.late_hold_next = False
                version = state.late_version
            if hold:
                state.late_held.set()
                state.late_release.wait(_LATE_HOLD_S)
                # The client may have gone (an abandoned read): nothing to answer.
                with contextlib.suppress(OSError):
                    self._reply(304, b"", {"ETag": _late_etag(1)})
                return
            if validator == _late_etag(version):
                self._reply(304, b"", {"ETag": _late_etag(version)})
                return
            body = f'{{"fetched": {version}}}'.encode()
            self._reply(200, body, {"Content-Type": "application/json", "ETag": _late_etag(version)})

        def _fas_reply(self) -> None:
            """fresh-after-store: a bare 304 to the current version's ETag, else
            200 with it; only step 4's 200 carries the freshness claims."""
            validator = (self.headers.get("If-None-Match") or "").strip()
            with state.lock:
                version = state.fas_version
                claims = state.fas_claims
            if validator == _fas_etag(version):
                self._reply(304, b"", {"ETag": _fas_etag(version)})
                return
            headers = {
                "Content-Type": "application/json",
                "ETag": _fas_etag(version),
                "Cache-Control": _FAS_CACHE_CONTROL,
            }
            if claims:
                headers["Freshness"] = "fresh"
                headers["Fresh-After"] = _FAS_TOKEN
            self._reply(200, f'{{"fetched": {version}}}'.encode(), headers)

        def _status_reply(self, code: int) -> None:
            headers = {"Content-Type": "application/json"}
            if code == 429:
                headers["Retry-After"] = "1"
            payload = b"" if code == 304 else b'{"error": "conformance status"}'
            self._reply(code, payload, headers)

        def _held_until_closed(self) -> bool:
            """Hold the reply until released (or 30 s), watching the connection.

            The request has been read whole, so the connection becoming
            readable with nothing to read, or reset, is the client ending the
            exchange: True. Released or timed out first: False.
            """
            deadline = time.monotonic() + 30
            # A selector, not select.select: that refuses a descriptor past
            # FD_SETSIZE, which a host process with many files open hands out.
            with selectors.DefaultSelector() as watch:
                watch.register(self.connection, selectors.EVENT_READ)
                while not state.release.is_set() and time.monotonic() < deadline:
                    try:
                        readable = bool(watch.select(0.02))
                        if readable and self.connection.recv(1, socket.MSG_PEEK) == b"":
                            return True
                    except OSError:
                        return True
                    if readable:
                        # Bytes past the request (none are expected): hold on, without spinning.
                        time.sleep(0.02)
            return False

        do_GET = _handle  # noqa: N815
        do_POST = _handle  # noqa: N815
        do_PUT = _handle  # noqa: N815
        do_DELETE = _handle  # noqa: N815

    return Handler


def _late_etag(version: int) -> str:
    return f'"late-304-{version}"'


def _fas_etag(version: int) -> str:
    return f'"fas-{version}"'


def _status_for(path: str) -> int | None:
    for prefix in ("/status/", f"/{_ACCOUNT}/projects/"):
        if path.startswith(prefix):
            tail = path[len(prefix) :].removesuffix(".json")
            return int(tail) if tail.isdigit() else None
    return None


class _Server:
    def __init__(self) -> None:
        self.state = _State()
        self._httpd = ThreadingHTTPServer(("127.0.0.1", 0), _handler(self.state))
        self._httpd.daemon_threads = True
        self._thread = threading.Thread(target=self._httpd.serve_forever, daemon=True)

    @property
    def base(self) -> str:
        port = self._httpd.server_address[1]
        return f"http://127.0.0.1:{port}"

    def __enter__(self) -> _Server:
        self._thread.start()
        return self

    def __exit__(self, *exc: Any) -> None:
        self.state.release.set()
        self.state.late_release.set()
        self._httpd.shutdown()
        self._httpd.server_close()


# -- the cases --------------------------------------------------------------


def _sends_request(base: str) -> ExecutorRequest:
    return ExecutorRequest(
        method="POST",
        url=f"{base}/sends?alpha=1&beta=two%20words",
        headers={
            "User-Agent": "basecamp-executor-conformance",
            "Accept": "application/json",
            "Content-Type": "application/json",
            "X-Conformance-Caller": "caller-value",
        },
        body=RequestBody.from_bytes(b'{"hello": "world", "n": 1}', content_type="application/json"),
        idempotent=False,
    )


def _check_sends(state: _State, request: ExecutorRequest, response: ExecutorResponse) -> None:
    seen = state.seen.get("sends")
    if seen is None:
        raise _Failed("the request never reached the server")
    _check(seen["method"] == "POST", f"method {seen['method']!r} reached the server, not 'POST'")
    _check(seen["target"] == "/sends?alpha=1&beta=two%20words", f"request target {seen['target']!r} changed")
    received = {k.lower(): v for k, v in seen["headers"]}
    # The request's headers are the complete set: an executor sets them, and one
    # that appends (an interceptor adding its own User-Agent) doubles them.
    for name in ("user-agent", "accept", "content-type"):
        count = sum(1 for k, _ in seen["headers"] if k.lower() == name)
        _check(count == 1, f"header {name} arrived {count} times, not exactly once")
    _check(state.count("/sends") == 1, f"the request reached the server {state.count('/sends')} times, not once")
    # The one header an executor may replace with the app's own (ideally with
    # the SDK's token kept): it must still be one non-empty agent, not two
    # folded into one comma-joined line.
    agent = received.get("user-agent", "")
    _check(
        agent.strip() != "" and not _is_joined_list(agent),
        f"User-Agent should arrive as one non-empty agent, arrived as {agent!r}",
    )
    for name, value in request.headers.items():
        if name.lower() == "user-agent":
            continue
        _check(received.get(name.lower()) == value, f"header {name} arrived as {received.get(name.lower())!r}")
    _check(seen["body"] == (request.body.data if request.body else b""), "the body arrived changed")
    _check(isinstance(response, ExecutorResponse), f"execute returned {type(response).__name__}")
    _check(response.status == 201, f"status came back {response.status}, not 201")
    headers = _headers(response)
    _check(headers.get("x-conformance-echo") == "echo", "response header X-Conformance-Echo did not come back")
    _check(bytes(response.body) == _ECHO_BODY, "response body came back changed")


def _is_joined_list(value: str) -> bool:
    """A comma outside a parenthesised comment (RFC 9110 section 5.6.5), where a
    User-Agent's product comments may carry their own: two values folded into one
    line. A line break is a folded line too."""
    if "\r" in value or "\n" in value:
        return True
    depth = 0
    escaped = False
    for char in value:
        if escaped:
            escaped = False
        elif char == "\\" and depth:
            escaped = True
        elif char == "(":
            depth += 1
        elif char == ")":
            depth = max(0, depth - 1)
        elif char == "," and depth == 0:
            return True
    return False


def _headers(response: ExecutorResponse) -> dict[str, str]:
    items = response.headers.items() if hasattr(response.headers, "items") else response.headers
    return {k.lower(): v for k, v in items}


def _get(base: str, path: str, headers: dict[str, str] | None = None, *, idempotent: bool = True) -> ExecutorRequest:
    return ExecutorRequest(
        method="GET",
        url=f"{base}{path}",
        headers={"User-Agent": "basecamp-executor-conformance", "Accept": "application/json", **(headers or {})},
        idempotent=idempotent,
    )


def _check_revalidated(state: _State, which: str, sent_before: int, response: object) -> None:
    """A response that says it is a revalidation must be one (SPEC section 13).

    The flag is never required: an unflagged response passes whatever it is. A
    flagged one fails unless the origin was asked during this execute, the last
    request carried the resource's ETag (so the server answered 304), and the
    response is the stored 200.
    """
    if not (isinstance(response, ExecutorResponse) and response.not_modified is True):
        return
    sent = state.sent(_PROBE_PATH)[sent_before:]
    _check(
        bool(sent),
        f"the {which} execute came back not_modified, and nothing reached the server during it; "
        "set it only when the origin answered this request 304",
    )
    _check(
        _PROBE_ETAG in (sent[-1] or ""),
        f"the {which} execute came back not_modified, and its last request carried If-None-Match "
        f"{sent[-1]!r}, not {_PROBE_ETAG}: the server answered it fresh",
    )
    _check(
        response.status == 200 and bytes(response.body or b"") == _PROBE_BODY,
        f"the {which} execute came back not_modified as a {response.status} with a body other than the stored 200's",
    )


def _check_status_response(code: int, response: object) -> None:
    if not isinstance(response, ExecutorResponse):
        raise _Failed(f"{code}: execute returned {type(response).__name__}")
    _check(response.status == code, f"{code} came back as {response.status}")
    if code == 429:
        _check(_headers(response).get("retry-after") == "1", "429's Retry-After did not come back")


def _check_mapped(code: int, error: BaseException | None) -> None:
    expected = STATUS_CODES[code]
    if not isinstance(error, BasecampError):
        raise _Failed(f"{code}: the client raised {error!r}, not a BasecampError")
    _check(error.code == expected, f"{code}: the client mapped it to {error.code!r}, not {expected!r}")
    _check(error.http_status == code, f"{code}: the client's error carries http_status {error.http_status!r}")
    if code == 429:
        _check(error.retry_after == 1, f"429: retry_after {error.retry_after!r}, not 1")


def _stream_data() -> bytes:
    return bytes((i * 31 + 7) % 251 for i in range(_STREAM_LENGTH))


def _stream_body(data: bytes, progress: list[tuple[int, int | None]]) -> RequestBody:
    def open_stream() -> Iterator[bytes]:
        for start in range(0, len(data), _STREAM_CHUNK):
            yield data[start : start + _STREAM_CHUNK]

    return RequestBody.from_stream(
        open_stream,
        content_type="application/octet-stream",
        length=len(data),
        on_progress=lambda sent, total: progress.append((sent, total)),
    )


def _stream_request(base: str, body: RequestBody) -> ExecutorRequest:
    return ExecutorRequest(
        method="POST",
        url=f"{base}/stream",
        headers={
            "User-Agent": "basecamp-executor-conformance",
            "Accept": "application/json",
            "Content-Type": "application/octet-stream",
        },
        body=body,
        idempotent=False,
    )


def _check_stream(
    data: bytes, response: object, progress: list[tuple[int, int | None]], *, declares_progress: bool
) -> None:
    import json

    if not isinstance(response, ExecutorResponse):
        raise _Failed(f"execute returned {type(response).__name__}")
    _check(response.status == 200, f"status {response.status}")
    got = json.loads(bytes(response.body))
    _check(got["length"] == len(data), f"{got['length']} bytes arrived, not {len(data)}")
    _check(got["sha256"] == hashlib.sha256(data).hexdigest(), "the bytes arrived out of order or changed")
    if not declares_progress:
        # Upload progress is a declared capability; an executor that does not
        # declare it owes the bytes only.
        return
    _check(bool(progress), "the executor declares supports_upload_progress and never called on_progress")
    _check(progress[-1][0] == len(data), f"the last progress report said {progress[-1][0]} bytes, not {len(data)}")


def _check_uploaded_once(uploads: int) -> None:
    # The upload is not idempotent: a second send is a second upload.
    _check(uploads == 1, f"the upload reached the server {uploads} times, not once")


def _config(base: str) -> Config:
    # The default retry budget: a client that retried under an executor would
    # show it in non-idempotent-once's execute count, which max_retries=1 hides.
    return Config(base_url=base)


class _CountingSync:
    def __init__(self, inner: Any) -> None:
        self.inner = inner
        self.calls = 0

    def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        self.calls += 1
        return self.inner.execute(request)


class _CountingAsync:
    def __init__(self, inner: Any) -> None:
        self.inner = inner
        self.calls = 0

    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        self.calls += 1
        return await self.inner.execute(request)


class _SuiteError(Exception):
    """errors-pass-through's own error type: no executor or SDK can know it."""


class _ThrowingSync:
    """The suite's executor for errors-pass-through: it raises, every time."""

    def __init__(self, error: _SuiteError) -> None:
        self.error = error

    def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        raise self.error


class _ThrowingAsync:
    def __init__(self, error: _SuiteError) -> None:
        self.error = error

    async def execute(self, request: ExecutorRequest) -> ExecutorResponse:
        raise self.error


def _check_passed_through(thrown: _SuiteError, surfaced: BaseException | None) -> None:
    """SPEC section 13: the executor's error reaches the caller as it threw it.

    The same instance: not a ``network`` error carrying it, not a copy.
    """
    if surfaced is thrown:
        return
    if surfaced is None:
        raise _Failed("the call succeeded; the executor raised on every execute")
    held = surfaced.__cause__ is thrown or getattr(surfaced, "cause", None) is thrown
    raise _Failed(
        f"the call surfaced {surfaced!r}, not the executor's own error"
        + (" (it wraps it; it must pass through unwrapped)" if held else "")
    )


def _check_none(failures: list[str]) -> None:
    """The cases that report every failure they find, not only the first."""
    if failures:
        raise _Failed("; ".join(failures))


def _status_text(error: BasecampError) -> str:
    return str(error.http_status) if error.http_status is not None else "none"


# write-redirect-not-followed: a write answered by a same-origin redirect,
# direct (a PUT answered 302, a POST answered 307) and through a client (a
# project update answered 302). The executor returns the 3xx and sends nothing
# to its Location (SPEC section 13 "Request Executor" rule 4, "Redirect
# Handling"): a followed write is a different write (bc3 302s a recurring
# entry's PUT to its occurrence) or a bodiless GET whose 200 reads as the
# write's success. Any request at the Location counts, whatever its method.


def _write_redirect_request(base: str, method: str, path: str) -> ExecutorRequest:
    return ExecutorRequest(
        method=method,
        url=f"{base}{path}",
        headers={
            "User-Agent": "basecamp-executor-conformance",
            "Accept": "application/json",
            "Content-Type": "application/json",
        },
        body=RequestBody.from_bytes(b'{"name":"redirected"}', content_type="application/json"),
        idempotent=method == "PUT",
        operation=OperationInfo(service="conformance", operation=f"Redirected{method}", is_mutation=True),
    )


def _write_redirect_failures(
    method: str, status: int, answer: object, error: BaseException | None, sent: int, followed: int
) -> list[str]:
    failures: list[str] = []
    if isinstance(error, BasecampError) and error.code == "api_error" and error.http_status == status:
        # The SDK's own verdict on the 3xx (a wrapped default stack's, say):
        # the redirect came back, as an error rather than a response.
        pass
    elif error is not None:
        failures.append(f"{method} answered {status}: executor raised {error!r} instead of returning the {status}")
    elif not isinstance(answer, ExecutorResponse):
        failures.append(f"{method} answered {status}: executor returned {type(answer).__name__}, not the {status}")
    elif answer.status != status:
        failures.append(f"{method} answered {status}: executor returned {answer.status}, not the {status}")
    if sent != 1:
        failures.append(f"{method} answered {status} reached the server {sent} times, not once")
    if followed != 0:
        failures.append(
            f"{method} answered {status} was followed: {followed} request(s) reached its Location; "
            "a write's redirect is returned, never followed"
        )
    return failures


def _client_write_redirect_failures(error: BaseException | None, calls: int, sent: int, followed: int) -> list[str]:
    failures: list[str] = []
    if error is None:
        failures.append("client: a project update answered 302 succeeded")
    elif isinstance(error, BasecampError):
        if error.code != "api_error" or error.http_status != 302:
            failures.append(
                f"client: a project update answered 302 surfaced as {error.code} (HTTP {_status_text(error)}), "
                "not api_error 302"
            )
    else:
        failures.append(f"client: a project update answered 302 raised {error!r}, not api_error 302")
    if calls != 1:
        failures.append(f"client: {calls} executes for one update, not 1")
    if sent != 1:
        failures.append(f"client: the update reached the server {sent} times, not once")
    if followed != 0:
        failures.append(f"client: the update's 302 was followed: {followed} request(s) reached its Location")
    return failures


# error-keeps-stored: a read stored, then the same read answered 503 (then
# 500), through a client, as observe reads: networkOnly to fetch, cacheOnly to
# read what is stored. Python has no cache-policy value, so each is the
# Cache-Control header the SDK's "No SDK store" path sets for that policy
# (SPEC section 13): no-cache for networkOnly, only-if-cached for cacheOnly, as
# cache-miss expresses its cache-only read. The 5xx surfaces as api_error and
# leaves the stored copy alone (SPEC section 13 "Request Executor" rule 3): an
# executor that answered the cache-only read before the 5xx answers it the
# same after, not with the error and not with a miss. One that stores nothing
# (a cache-only miss after the first read) must still miss after the 5xx, not
# serve the error it stored. A hit is the stored copy only when the body the
# executor answered with is, byte for byte, the body the server sent: the
# case's client runs over a recorder that keeps that body, since a decoded
# project would let a re-encoded or partly rewritten copy pass.


class _StoredBodyRecorder:
    """Keeps the body the executor answered the stored resource's last read with."""

    def __init__(self, inner: Any) -> None:
        self.inner = inner
        self.body: bytes | None = None

    def _recorded(self, request: ExecutorRequest, response: Any) -> Any:
        if urlsplit(request.url).path == _STORED_PATH and isinstance(response, ExecutorResponse):
            # As the SDK reads an executor's body: None is empty, any buffer its bytes.
            body = response.body
            if body is None:
                self.body = b""
            elif isinstance(body, bytes | bytearray | memoryview):
                self.body = bytes(body)
            else:
                self.body = None
        return response

    def execute(self, request: ExecutorRequest) -> Any:
        self.body = None
        return self._recorded(request, self.inner.execute(request))


class _AsyncStoredBodyRecorder(_StoredBodyRecorder):
    async def execute(self, request: ExecutorRequest) -> Any:  # type: ignore[override]
        self.body = None
        return self._recorded(request, await self.inner.execute(request))


def _network_only() -> RequestOptions:
    return RequestOptions(headers={"Cache-Control": "no-cache"})


def _cache_only() -> RequestOptions:
    return RequestOptions(headers={"Cache-Control": "only-if-cached"})


#: What a cache-only read through a client came back with: ("hit", name), the
#: name standing for the stored copy only when the body was the stored one
#: byte for byte; ("miss", "") or ("other", what happened).
_CachedRead = tuple[str, str]


def _cached_read(project: object, error: BaseException | None, body: bytes | None) -> _CachedRead:
    if error is None:
        name = project.get("name") if isinstance(project, dict) else None
        if body != _STORED_BODY:
            return ("hit", f"{name} in a body other than the one the server sent")
        return ("hit", str(name))
    if isinstance(error, BasecampError) and error.code == "cache_miss":
        return ("miss", "")
    if isinstance(error, BasecampError):
        return ("other", f"surfaced {error.code} (HTTP {_status_text(error)})")
    return ("other", f"raised {error!r}")


def _first_read_failures(project: object, error: BaseException | None) -> list[str]:
    if error is not None:
        raise _Failed(f"the first read failed: {error!r}")
    name = project.get("name") if isinstance(project, dict) else project
    return [] if name == _STORED_NAME else [f"the first read came back as {name}"]


def _stores(read: _CachedRead, failures: list[str]) -> bool:
    """Whether the first cache-only read hit; anything but a hit or a miss ends the case."""
    kind, what = read
    if kind == "hit":
        if what != _STORED_NAME:
            failures.append(f"the cache-only read after the first read came back as {what}")
        return True
    if kind == "miss":
        return False
    failures.append(f"the cache-only read after the first read {what}, not the stored copy or cache_miss")
    raise _Failed("; ".join(failures))


def _failing_read_failures(status: int, error: BaseException | None) -> list[str]:
    if error is None:
        return [f"{status}: the read answered {status} succeeded"]
    if not isinstance(error, BasecampError):
        return [f"{status}: the read raised {error!r}, not api_error {status}"]
    if error.code != "api_error" or error.http_status != status:
        return [f"{status}: the read surfaced {error.code} (HTTP {_status_text(error)}), not api_error {status}"]
    return []


def _after_failure_failures(status: int, read: _CachedRead, stores: bool) -> list[str]:
    kind, what = read
    if kind == "hit":
        if stores and what == _STORED_NAME:
            return []
        return [f"{status}: the cache-only read after it came back as {what}, not the stored copy"]
    if kind == "miss":
        if not stores:
            return []
        return [
            f"{status}: the cache-only read after it missed: the {status} removed the stored copy, "
            "which a 5xx leaves alone"
        ]
    return [f"{status}: the cache-only read after it {what}: the {status} replaced the stored copy"]


# redirected-read-whole: a download's hop 1 (SPEC section 14) as the SDK sends
# it (a GET carrying only User-Agent, default policy, the download's operation
# and retry policy), answered with a long-lived 302 and no body to a file on
# the same origin, executed three times, so an executor that stores the first
# answer serves the later ones from its store. Each answer is the redirect
# itself (the SDK reads its Location and fetches the file) or the file (the
# executor followed it). A 2xx with any other body is what the SDK hands the
# caller as the file: an executor that keeps the redirect's empty body under
# the download's URL as a 2xx serves an empty file.

_DOWNLOAD_READS = 3


def _download_request(base: str) -> ExecutorRequest:
    config = _config(base)
    return ExecutorRequest(
        method="GET",
        url=f"{base}{_DOWNLOAD_PATH}",
        headers={"User-Agent": "basecamp-executor-conformance"},
        idempotent=True,
        operation=_DOWNLOAD_INFO,
        operation_id="DownloadURL",
        retry_policy=retry_policy_for({}, "GET", download=True, cap=config.max_retries, base_delay=config.base_delay),
    )


def _redirects_to_file(request_url: str, location: str) -> bool:
    """Whether a Location, resolved against hop 1's URL, is the server's file URL.

    The whole resolved URL, compared as a string: scheme, userinfo, host, port,
    escaped path and query.
    """
    try:
        return urljoin(request_url, location) == urljoin(request_url, _DOWNLOAD_FILE_LOCATION)
    except ValueError:
        return False


def _download_read_failures(request_url: str, read: int, answer: object, error: BaseException | None) -> list[str]:
    label = f"read {read}"
    if error is not None:
        return [f"{label}: execute raised {error!r}"]
    if not isinstance(answer, ExecutorResponse):
        return [f"{label}: execute returned {type(answer).__name__}"]
    status = answer.status
    if 300 <= status <= 399:
        # The redirect as the server sent it: its 302, and its Location naming
        # the file on the hop-1 URL's origin.
        location = _headers(answer).get("location", "")
        if status != 302 or not location or not _redirects_to_file(request_url, location):
            return [
                f"{label}: returned {status} with Location {location or 'missing'}, not the redirect the server sent"
            ]
        return []
    if 200 <= status <= 299:
        body = bytes(answer.body or b"")
        if body != _DOWNLOAD_FILE:
            return [
                f"{label}: returned {status} with {len(body)} bytes that are not the file; "
                f"a redirect's empty body kept as a {status} is handed to the caller as the file"
            ]
        return []
    return [f"{label}: returned {status}, not the redirect or the file"]


def _ryw_read_failures(state: _State, project: object, error: BaseException | None) -> list[str]:
    """read-your-writes' tokened read: carried the update's token once, and returned the stale body."""
    if error is not None:
        raise _Failed(f"the read after the update failed: {error!r}")
    with state.lock:
        reads = [list(r) for r in state.ryw_reads]
    failures: list[str] = []
    if reads != [[_RYW_TOKEN]]:
        failures.append(
            f"the read after the update reached the server with Fresh-After {reads!r}, not [{_RYW_TOKEN!r}] once: "
            "the executor must return the update's Fresh-After and send the read's as given"
        )
    name = project.get("name") if isinstance(project, dict) else project
    if name != _RYW_NAME:
        failures.append(f"the stale read came back as {name!r}, not the body the server sent")
    return failures


def _ryw_cache_only_failures(error: BaseException | None, failures: list[str]) -> list[str]:
    """read-your-writes' cache-only read must miss: the stale answer was never stored."""
    if error is None:
        failures.append("the cache-only read after the stale read hit: the executor stored a Freshness: stale answer")
    elif not (isinstance(error, BasecampError) and error.code == "cache_miss"):
        failures.append(f"the cache-only read after the stale read raised {error!r}, not cache_miss")
    return failures


# late-304: a 304 that arrives after a newer response was stored refreshes
# only the entry its own request validated (SPEC section 13, "Page walks";
# section 17 step 2), never writing the older entry back over the newer one.
# A plain GET stores version 1; read A, a network-only GET (so a store with a
# fresh entry still puts it on the wire), goes out carrying If-None-Match for
# it, and the server holds its reply; meanwhile read B, a network-only GET
# too, is answered 200 with version 2 under another ETag; then A is answered
# with a bare 304. A must come back 2xx, and a cache-only read
# must answer version 2. Python has no page walks, so only the half outside
# one runs.

_LATE_LABEL = "outside a walk"

#: What a cache-only read of late-304's URL came back with: ("hit", version),
#: ("miss", "") or ("other", what happened).
_LateRead = tuple[str, str]


def _late_get(base: str, cache_control: str | None = None) -> ExecutorRequest:
    """A GET of late-304's URL: plain, or with a cache policy as a client call carries one."""
    if cache_control is None:
        return _get(base, _LATE_PATH)
    options = RequestOptions(headers={"Cache-Control": cache_control})
    return dataclasses.replace(_get(base, _LATE_PATH, {"Cache-Control": cache_control}), request_options=options)


def _late_read(answer: object, error: BaseException | None) -> _LateRead:
    if isinstance(error, ExecutorCacheMiss):
        return ("miss", "")
    if error is not None:
        return ("other", f"raised {error!r}")
    if not isinstance(answer, ExecutorResponse):
        return ("other", f"returned {type(answer).__name__}")
    if answer.status == 504:
        return ("miss", "")
    if not 200 <= answer.status <= 299:
        return ("other", f"came back {answer.status}")
    try:
        fetched = json.loads(bytes(answer.body or b"")).get("fetched")
    except (ValueError, TypeError, AttributeError):
        fetched = None
    return ("hit", "unknown" if fetched is None else str(fetched))


def _late_stores(read: _LateRead) -> bool:
    """Whether the cache-only read after the first read hit: a miss means it stores nothing."""
    kind, what = read
    if kind == "other":
        raise _Failed(f"{_LATE_LABEL}: the cache-only read after the first read {what}")
    return kind == "hit"


def _late_answer_failures(answer: object, error: BaseException | None) -> list[str]:
    """Read A, answered 304 once a newer 200 was stored, must come back 2xx."""
    prefix = f"{_LATE_LABEL}: read A, answered 304 after a newer 200 was stored, came back"
    if error is not None:
        return [f"{prefix} as {error!r}"]
    if not isinstance(answer, ExecutorResponse):
        return [f"{prefix} as {type(answer).__name__}"]
    if not 200 <= answer.status <= 299:
        return [f"{prefix} with {answer.status}"]
    return []


def _late_after_failures(read: _LateRead) -> list[str]:
    if read == ("hit", "2"):
        return []
    kind, what = read
    described = "missed" if kind == "miss" else what if kind == "other" else f"answered version {what}"
    return [f"{_LATE_LABEL}: after a 304 for version 1 arrived late, the cache-only read {described}, not version 2"]


def _late_neither() -> str:
    return f"{_LATE_LABEL}: read A neither reached the server nor came back within {int(_LATE_WAIT_S * 1000)}ms"


def _late_unanswered() -> str:
    return (
        f"{_LATE_LABEL}: read A, answered 304 after a newer 200 was stored, "
        f"did not come back within {int(_LATE_WAIT_S * 1000)}ms"
    )


class _InThread:
    """A sync executor call on a daemon thread of its own, its outcome kept."""

    def __init__(self, call: Callable[[], object]) -> None:
        self.answer: object = None
        self.error: BaseException | None = None
        self.done = threading.Event()
        threading.Thread(target=self._run, args=(call,), daemon=True).start()

    def _run(self, call: Callable[[], object]) -> None:
        try:
            self.answer = call()
        except Exception as e:  # noqa: BLE001 - the case judges whatever came back
            self.error = e
        finally:
            self.done.set()


def _retrieved(task: asyncio.Future[Any]) -> None:
    """Retrieve a finished task's outcome, so asyncio never reports it unretrieved."""
    if not task.cancelled():
        task.exception()


# fresh-after-store: a GET carrying Fresh-After goes to the origin, is
# revalidated and stored, and no freshness claim is stored (SPEC section 13
# "Cache Policy and Reactive Reads", "Reads that carry Fresh-After"; section 17
# ON REQUEST step 4). Six direct executes, each a step of the generator below,
# which one driver per suite runs: it yields each request and is sent back
# (answer, error).

#: What one step's execute came back with.
_Outcome = tuple[object, BaseException | None]
#: A case's steps: each yields a request and is sent back its outcome.
_Steps = Generator[ExecutorRequest, _Outcome, None]


def _fas_get(base: str, headers: dict[str, str] | None = None, cache_control: str | None = None) -> ExecutorRequest:
    """A GET of fresh-after-store's URL, a cache policy in its options when it has one, as a client call carries it."""
    sent = {**(headers or {})}
    if cache_control is not None:
        sent["Cache-Control"] = cache_control
    request = _get(base, _FAS_PATH, sent)
    if cache_control is None:
        return request
    return dataclasses.replace(request, request_options=RequestOptions(headers={"Cache-Control": cache_control}))


def _claims(answer: object) -> list[str]:
    """The freshness claims an answer carries: Freshness and Fresh-After, by name."""
    if not isinstance(answer, ExecutorResponse):
        return []
    names = _headers(answer)
    return [n for n in ("Freshness", "Fresh-After") if n.lower() in names]


def _fresh_after_store(base: str, state: _State) -> _Steps:  # noqa: C901 - six steps, one story
    """The case's steps; each ``yield`` is one execute, answered with (answer, error)."""
    state.fas_set(1, claims=False)
    tokened = {"Fresh-After": _FAS_TOKEN}

    def reached(before: int) -> list[str | None]:
        """The If-None-Match of each request that reached the server since ``before`` (only-if-cached aside)."""
        return state.sent(_FAS_PATH)[before:]

    # (1) Version 1, ETag 1, fresh for an hour.
    answer, error = yield _fas_get(base)
    first = _late_read(answer, error)
    _check(first == ("hit", "1"), f"step 1, a plain GET, {_described(first)}, not version 1")

    # (2) networkOnly: whether the executor sends validators.
    before = len(state.sent(_FAS_PATH))
    yield _fas_get(base, cache_control="no-cache")
    validates = _fas_etag(1) in reached(before)

    # (3) cacheOnly: whether the executor has a store.
    answer, error = yield _fas_get(base, cache_control="only-if-cached")
    third = _late_read(answer, error)
    _check(third[0] != "other", f"step 3, a cache-only GET, {third[1]}")
    stores = third[0] == "hit"
    _check(not stores or third == ("hit", "1"), f"step 3, a cache-only GET, {_described(third)}, not version 1")

    failures: list[str] = []
    # (4) Default policy, carrying Fresh-After and Cache-Control: no-cache, as
    # the SDK sends it (no policy in its options): to the origin, revalidating.
    state.fas_set(2, claims=True)
    before = len(state.sent(_FAS_PATH))
    bare = state.bare_count(_FAS_PATH)
    answer, error = yield _fas_get(base, {**tokened, "Cache-Control": "no-cache"})
    state.fas_set(2, claims=False)
    sent = reached(before)
    if state.bare_count(_FAS_PATH) == bare:
        failures.append("step 4, a GET carrying Fresh-After, never reached the server: it was answered from the store")
    elif validates and _fas_etag(1) not in sent:
        failures.append(
            "step 4, a GET carrying Fresh-After, reached the server without If-None-Match for the stored entry: "
            "the store stepped aside for it"
        )
    fourth = _late_read(answer, error)
    if fourth != ("hit", "2"):
        failures.append(f"step 4, which the server answered with version 2, {_described(fourth)}")
    else:
        # Both headers come back with it: the SDK captures the token and judges require from them.
        got = _headers(answer)  # type: ignore[arg-type]
        missing = [
            name
            for name, value in (("Freshness", "fresh"), ("Fresh-After", _FAS_TOKEN))
            if got.get(name.lower()) != value
        ]
        if missing:
            failures.append(
                f"step 4, answered 200 with Freshness: fresh and a Fresh-After token, came back without "
                f"{' and '.join(missing)} as the server sent it"
            )

    # (5) cacheOnly: version 2, without the claims step 4's 200 carried.
    answer, error = yield _fas_get(base, cache_control="only-if-cached")
    fifth = _late_read(answer, error)
    if stores and fifth != ("hit", "2"):
        failures.append(f"step 5, a cache-only GET after step 4's 200, {_described(fifth)}, not version 2")
    elif not stores and fifth[0] == "other":
        failures.append(f"step 5, a cache-only GET, {fifth[1]}")
    if fifth[0] == "hit" and _claims(answer):
        failures.append(f"step 5, a cache-only GET, answered with a stored {' and '.join(_claims(answer))}")

    # (6) networkOnly, carrying Fresh-After, as the SDK sends it: a bare 304
    # to a matching validator; the answer carries no stored claim.
    before = len(state.sent(_FAS_PATH))
    bare = state.bare_count(_FAS_PATH)
    answer, error = yield _fas_get(base, tokened, cache_control="no-cache")
    if state.bare_count(_FAS_PATH) == bare:
        failures.append(
            "step 6, a GET carrying Fresh-After and no-cache, never reached the server: it was answered from the store"
        )
    elif validates and stores and _fas_etag(2) not in reached(before):
        failures.append(
            "step 6, a GET carrying Fresh-After and no-cache, reached the server without If-None-Match for version 2"
        )
    sixth = _late_read(answer, error)
    if sixth != ("hit", "2"):
        failures.append(f"step 6, which the server answered with version 2 or a 304 for it, {_described(sixth)}")
    elif _claims(answer):
        failures.append(
            f"step 6, answered by a bare 304, came back carrying {' and '.join(_claims(answer))} the 304 did not have"
        )
    _check_none(failures)


def _described(read: _LateRead) -> str:
    kind, what = read
    if kind == "miss":
        return "missed"
    if kind == "other":
        return what
    return f"answered version {what}"


def _drive(steps: _Steps, execute: Callable[[ExecutorRequest], object]) -> None:
    """Runs a case's steps with a sync executor."""
    try:
        request = next(steps)
        while True:
            outcome: _Outcome
            try:
                outcome = (execute(request), None)
            except Exception as e:  # noqa: BLE001 - the case judges whatever came back
                outcome = (None, e)
            request = steps.send(outcome)
    except StopIteration:
        return


async def _drive_async(steps: _Steps, execute: Callable[[ExecutorRequest], Any]) -> None:
    """Runs a case's steps with an async executor."""
    try:
        request = next(steps)
        while True:
            outcome: _Outcome
            try:
                outcome = (await execute(request), None)
            except Exception as e:  # noqa: BLE001 - the case judges whatever came back
                outcome = (None, e)
            request = steps.send(outcome)
    except StopIteration:
        return


def _run(name: str, fn: Callable[[], None]) -> CaseResult:
    try:
        fn()
    except _Failed as e:
        return CaseResult(name, FAILED, str(e))
    except Exception as e:  # noqa: BLE001 - the report carries whatever failed
        return CaseResult(name, FAILED, f"{type(e).__name__}: {e}")
    return CaseResult(name, PASSED)


def run_executor_conformance(executor: Any) -> ExecutorConformanceReport:
    """Run the executor conformance cases against a sync executor."""
    results: list[CaseResult] = []
    with _Server() as server:
        base = server.base
        state = server.state

        def account(inner: Any) -> Any:
            return Client(executor=inner, config=_config(base)).for_account(_ACCOUNT)

        def sends() -> None:
            request = _sends_request(base)
            _check_sends(state, request, executor.execute(request))

        def statuses() -> None:
            for code in STATUS_CODES:
                _check_status_response(code, executor.execute(_get(base, f"/status/{code}", idempotent=False)))
            for code in STATUS_CODES:
                error: BaseException | None = None
                try:
                    account(executor).projects.get(project_id=code)
                except BaseException as e:  # noqa: BLE001
                    error = e
                _check_mapped(code, error)

        def once() -> None:
            path = f"/once/{uuid.uuid4().hex}"
            request = ExecutorRequest(
                method="POST",
                url=f"{base}{path}",
                headers={"User-Agent": "basecamp-executor-conformance", "Accept": "application/json"},
                idempotent=False,
            )
            # The 503 must come back as a response: an executor that raises
            # instead leaves the client to surface a retryable network error
            # for a POST the server already received.
            answer: object = None
            with contextlib.suppress(Exception):
                answer = executor.execute(request)
            _check(
                isinstance(answer, ExecutorResponse) and answer.status == 503,
                f"a non-idempotent 503 came back as {answer!r}, not the 503 response",
            )
            _check(state.count(path) == 1, f"a non-idempotent 503 reached the server {state.count(path)} times")
            counting = _CountingSync(executor)
            failure: BaseException | None = None
            try:
                account(counting).projects.get(project_id=503)
            except Exception as e:  # noqa: BLE001
                failure = e
            _check(counting.calls == 1, f"the client called execute {counting.calls} times for one call")
            _check(
                isinstance(failure, BasecampError) and failure.code == "api_error" and failure.http_status == 503,
                f"the client's call surfaced {failure!r}, not api_error 503",
            )

        def cache_miss() -> None:
            path = f"/cache/{uuid.uuid4().hex}"
            request = _get(base, path, {"Cache-Control": "only-if-cached"})
            try:
                response = executor.execute(request)
            except ExecutorCacheMiss:
                pass
            else:
                _check(
                    isinstance(response, ExecutorResponse) and response.status == 504,
                    f"an only-if-cached miss came back {getattr(response, 'status', response)!r}, not 504 or CacheMiss",
                )
            # A miss is final: an executor that retries it, or that answers
            # it by going to the origin again, reaches the server more than once.
            _check(state.count(path) <= 1, f"an only-if-cached miss reached the server {state.count(path)} times")
            # An executor may answer the miss from its own store without
            # sending; whatever it sends must carry the directive, or the origin
            # served a full read the miss it reports hides.
            _check(state.bare_count(path) == 0, f"{path} reached the server without only-if-cached")
            before = state.count(_CACHE_PATH)
            bare_before = state.bare_count(_CACHE_PATH)
            error: BaseException | None = None
            try:
                account(executor).projects.get(
                    project_id=_CACHE_PROJECT,
                    request_options=RequestOptions(headers={"Cache-Control": "only-if-cached"}),
                )
            except BaseException as e:  # noqa: BLE001
                error = e
            hits = state.count(_CACHE_PATH) - before
            _check(hits <= 1, f"the client's only-if-cached miss reached the server {hits} times")
            _check(
                state.bare_count(_CACHE_PATH) == bare_before,
                f"client: {_CACHE_PATH} reached the server without only-if-cached",
            )
            _check(
                isinstance(error, BasecampError) and error.code == "cache_miss",
                f"the client surfaced {error!r}, not cache_miss",
            )
            _check(not getattr(error, "retryable", True), "the client's cache_miss is retryable; a miss is final")

        def streaming() -> None:
            data = _stream_data()
            progress: list[tuple[int, int | None]] = []
            before = state.count("/stream")
            _check_stream(
                data,
                executor.execute(_stream_request(base, _stream_body(data, progress))),
                progress,
                declares_progress=supports_upload_progress(executor),
            )
            _check_uploaded_once(state.count("/stream") - before)

        def revalidation() -> None:
            client = account(executor)
            for read in ("first", "second"):
                try:
                    project = client.projects.get(project_id=_ETAG_PROJECT)
                except BasecampError as e:
                    raise _Failed(
                        f"the {read} read raised {e.code} (HTTP {e.http_status}); an executor that sends "
                        "If-None-Match must answer a 304 with its stored 200"
                    ) from None
                _check(project.get("name") == "revalidated", f"the {read} read came back {project!r}")
            for which in ("first", "second"):
                before = len(state.sent(_PROBE_PATH))
                _check_revalidated(state, which, before, executor.execute(_get(base, _PROBE_PATH)))

        def write_redirect() -> None:
            failures: list[str] = []
            for method, path, status in _WRITE_REDIRECTS:
                landed, sent = state.count(_LANDED_PATH), state.count(path)
                answer: object = None
                error: BaseException | None = None
                try:
                    answer = executor.execute(_write_redirect_request(base, method, path))
                except Exception as e:  # noqa: BLE001
                    error = e
                failures += _write_redirect_failures(
                    method, status, answer, error, state.count(path) - sent, state.count(_LANDED_PATH) - landed
                )
            counting = _CountingSync(executor)
            client = Client(executor=counting, config=_config(base)).for_account(str(_WRITE_REDIRECT_ACCOUNT))
            landed, sent = state.count(_LANDED_PATH), state.count(_WRITE_REDIRECT_CLIENT_PATH)
            failure: BaseException | None = None
            try:
                client.projects.update(project_id=_WRITE_REDIRECT_ACCOUNT, name="redirected")
            except Exception as e:  # noqa: BLE001
                failure = e
            failures += _client_write_redirect_failures(
                failure,
                counting.calls,
                state.count(_WRITE_REDIRECT_CLIENT_PATH) - sent,
                state.count(_LANDED_PATH) - landed,
            )
            _check_none(failures)

        def error_keeps_stored() -> None:
            recorder = _StoredBodyRecorder(executor)
            projects = account(recorder).projects

            def read(options: RequestOptions) -> tuple[object, BaseException | None]:
                try:
                    return projects.get(project_id=_STORED_PROJECT, request_options=options), None
                except Exception as e:  # noqa: BLE001
                    return None, e

            def cached_read() -> _CachedRead:
                return _cached_read(*read(_cache_only()), recorder.body)

            try:
                failures = _first_read_failures(*read(_network_only()))
                stores = _stores(cached_read(), failures)
                for status in _FAILING_STATUSES:
                    state.failing_status = status
                    failures += _failing_read_failures(status, read(_network_only())[1])
                    failures += _after_failure_failures(status, cached_read(), stores)
            finally:
                state.failing_status = None
            _check_none(failures)

        def redirected_read_whole() -> None:
            failures: list[str] = []
            for read in range(1, _DOWNLOAD_READS + 1):
                answer: object = None
                error: BaseException | None = None
                try:
                    answer = executor.execute(_download_request(base))
                except Exception as e:  # noqa: BLE001
                    error = e
                failures += _download_read_failures(f"{base}{_DOWNLOAD_PATH}", read, answer, error)
            _check_none(failures)

        results.append(_run("sends-as-given", sends))
        results.append(_run("statuses-pass-through", statuses))
        results.append(_run("non-idempotent-once", once))
        results.append(_run("write-redirect-not-followed", write_redirect))
        results.append(_run("cache-miss", cache_miss))
        results.append(_run("revalidation", revalidation))
        results.append(_run("error-keeps-stored", error_keeps_stored))
        results.append(_run("redirected-read-whole", redirected_read_whole))
        results.append(_run("streaming-body", streaming))

        def errors_pass_through() -> None:
            # The suite's executor, not the app's: this checks the SDK side
            # of the seam, the version the app links.
            thrown = _SuiteError("errors-pass-through")
            surfaced: BaseException | None = None
            try:
                account(_ThrowingSync(thrown)).projects.get(project_id=_CACHE_PROJECT)
            except Exception as e:  # noqa: BLE001
                surfaced = e
            _check_passed_through(thrown, surfaced)

        def read_your_writes() -> None:
            # One client throughout: the token lives in its jar.
            projects = account(executor).projects
            try:
                projects.update(project_id=_RYW_PROJECT, name="Updated")
            except BasecampError as e:
                raise _Failed(f"the update failed: {e.code} (HTTP {e.http_status})") from None
            project: object = None
            error: BaseException | None = None
            try:
                project = projects.get(project_id=_RYW_PROJECT)
            except Exception as e:  # noqa: BLE001
                error = e
            failures = _ryw_read_failures(state, project, error)
            miss: BaseException | None = None
            try:
                projects.get(project_id=_RYW_PROJECT, request_options=_cache_only())
            except Exception as e:  # noqa: BLE001
                miss = e
            _check_none(_ryw_cache_only_failures(miss, failures))

        def late_304() -> None:
            state.late_reset()

            def cached() -> _LateRead:
                try:
                    return _late_read(executor.execute(_late_get(base, "only-if-cached")), None)
                except Exception as e:  # noqa: BLE001
                    return _late_read(None, e)

            # Version 1, stored by a plain read.
            executor.execute(_late_get(base))
            if not _late_stores(cached()):
                return  # it stores nothing: no store to overwrite
            a: _InThread | None = None
            try:
                # A: the read whose 304 arrives late, sent from a thread of its own.
                state.late_arm(True)
                a = _InThread(lambda: executor.execute(_late_get(base, "no-cache")))
                deadline = time.monotonic() + _LATE_WAIT_S
                while not (state.late_held.is_set() or a.done.is_set()) and time.monotonic() < deadline:
                    time.sleep(0.01)
                state.late_arm(False)
                if not state.late_held.is_set():
                    _check(a.done.is_set(), _late_neither())
                    return  # it sent no If-None-Match for version 1: nothing comes back late

                # B: version 2, under another ETag, stored while A's 304 is held.
                state.late_answer(2)
                b = _InThread(lambda: executor.execute(_late_get(base, "no-cache")))
                if not b.done.wait(_LATE_WAIT_S):
                    # B waits on A (one connection, or coalesced reads): no newer entry can land first.
                    state.late_release.set()
                    b.done.wait(_LATE_WAIT_S)
                    return
                if cached() != ("hit", "2"):
                    return  # B's 200 was not stored: nothing newer for A's 304 to overwrite
                if a.done.is_set():
                    return  # A ended before its reply (its own timeout): no 304 comes back late

                state.late_release.set()
                _check(a.done.wait(_LATE_WAIT_S), _late_unanswered())
                failures = _late_answer_failures(a.answer, a.error)
                failures += _late_after_failures(cached())
                _check_none(failures)
            finally:
                state.late_arm(False)
                state.late_release.set()
                if a is not None:
                    a.done.wait(_LATE_WAIT_S)

        results.append(
            CaseResult(
                "cancellation",
                NOT_APPLICABLE,
                "sync Python has no per-call cancellation; run_executor_conformance_async runs this case",
            )
        )
        results.append(_run("read-your-writes", read_your_writes))
        results.append(_run("fresh-after-store", lambda: _drive(_fresh_after_store(base, state), executor.execute)))
        results.append(_run("late-304", late_304))
        results.append(_run("errors-pass-through", errors_pass_through))
    return ExecutorConformanceReport(tuple(results))


async def run_executor_conformance_async(executor: Any) -> ExecutorConformanceReport:
    """Run the executor conformance cases against an async executor."""
    results: list[CaseResult] = []
    with _Server() as server:
        base = server.base
        state = server.state

        def account(inner: Any) -> Any:
            return AsyncClient(executor=inner, config=_config(base)).for_account(_ACCOUNT)

        async def run(name: str, fn: Callable[[], Any]) -> CaseResult:
            try:
                await fn()
            except _Failed as e:
                return CaseResult(name, FAILED, str(e))
            except asyncio.CancelledError:
                raise
            except Exception as e:  # noqa: BLE001
                return CaseResult(name, FAILED, f"{type(e).__name__}: {e}")
            return CaseResult(name, PASSED)

        async def sends() -> None:
            request = _sends_request(base)
            _check_sends(state, request, await executor.execute(request))

        async def statuses() -> None:
            for code in STATUS_CODES:
                _check_status_response(code, await executor.execute(_get(base, f"/status/{code}", idempotent=False)))
            for code in STATUS_CODES:
                error: BaseException | None = None
                try:
                    await account(executor).projects.get(project_id=code)
                except Exception as e:  # noqa: BLE001
                    error = e
                _check_mapped(code, error)

        async def once() -> None:
            path = f"/once/{uuid.uuid4().hex}"
            request = ExecutorRequest(
                method="POST",
                url=f"{base}{path}",
                headers={"User-Agent": "basecamp-executor-conformance", "Accept": "application/json"},
                idempotent=False,
            )
            # The 503 must come back as a response: an executor that raises
            # instead leaves the client to surface a retryable network error
            # for a POST the server already received.
            answer: object = None
            with contextlib.suppress(Exception):
                answer = await executor.execute(request)
            _check(
                isinstance(answer, ExecutorResponse) and answer.status == 503,
                f"a non-idempotent 503 came back as {answer!r}, not the 503 response",
            )
            _check(state.count(path) == 1, f"a non-idempotent 503 reached the server {state.count(path)} times")
            counting = _CountingAsync(executor)
            failure: BaseException | None = None
            try:
                await account(counting).projects.get(project_id=503)
            except Exception as e:  # noqa: BLE001
                failure = e
            _check(counting.calls == 1, f"the client called execute {counting.calls} times for one call")
            _check(
                isinstance(failure, BasecampError) and failure.code == "api_error" and failure.http_status == 503,
                f"the client's call surfaced {failure!r}, not api_error 503",
            )

        async def cache_miss() -> None:
            path = f"/cache/{uuid.uuid4().hex}"
            request = _get(base, path, {"Cache-Control": "only-if-cached"})
            try:
                response = await executor.execute(request)
            except ExecutorCacheMiss:
                pass
            else:
                _check(
                    isinstance(response, ExecutorResponse) and response.status == 504,
                    f"an only-if-cached miss came back {getattr(response, 'status', response)!r}, not 504 or CacheMiss",
                )
            # A miss is final: an executor that retries it, or that answers
            # it by going to the origin again, reaches the server more than once.
            _check(state.count(path) <= 1, f"an only-if-cached miss reached the server {state.count(path)} times")
            # An executor may answer the miss from its own store without
            # sending; whatever it sends must carry the directive, or the origin
            # served a full read the miss it reports hides.
            _check(state.bare_count(path) == 0, f"{path} reached the server without only-if-cached")
            before = state.count(_CACHE_PATH)
            bare_before = state.bare_count(_CACHE_PATH)
            error: BaseException | None = None
            try:
                await account(executor).projects.get(
                    project_id=_CACHE_PROJECT,
                    request_options=RequestOptions(headers={"Cache-Control": "only-if-cached"}),
                )
            except Exception as e:  # noqa: BLE001
                error = e
            hits = state.count(_CACHE_PATH) - before
            _check(hits <= 1, f"the client's only-if-cached miss reached the server {hits} times")
            _check(
                state.bare_count(_CACHE_PATH) == bare_before,
                f"client: {_CACHE_PATH} reached the server without only-if-cached",
            )
            _check(
                isinstance(error, BasecampError) and error.code == "cache_miss",
                f"the client surfaced {error!r}, not cache_miss",
            )
            _check(not getattr(error, "retryable", True), "the client's cache_miss is retryable; a miss is final")

        async def streaming() -> None:
            data = _stream_data()
            progress: list[tuple[int, int | None]] = []
            before = state.count("/stream")
            response = await executor.execute(_stream_request(base, _stream_body(data, progress)))
            _check_stream(data, response, progress, declares_progress=supports_upload_progress(executor))
            _check_uploaded_once(state.count("/stream") - before)

        async def cancellation() -> None:
            task = asyncio.ensure_future(account(executor).projects.get(project_id=_HOLD_PROJECT))
            # A call that outlives the case ends once the reply is released;
            # retrieving its outcome then keeps asyncio from reporting it.
            task.add_done_callback(lambda t: t.cancelled() or t.exception())
            loop = asyncio.get_running_loop()
            # The held reply is released only after the verdict, pass or fail,
            # so a send the executor left running can finish and nothing leaks.
            # Every wait on the call is bounded: an executor that defers or
            # ignores the cancel fails the case rather than stalling the suite.
            try:
                held = await loop.run_in_executor(None, state.held.wait, _HOLD_WAIT_S)
                if not held:
                    task.cancel()
                    await asyncio.wait({task}, timeout=_CLOSE_WAIT_S)
                    raise _Failed("the held request never reached the server")
                _check(not task.done(), "the call finished while the server held its response")
                task.cancel()
                done, _ = await asyncio.wait({task}, timeout=_CLOSE_WAIT_S)
                _check(bool(done), "cancelling the call did not end it while the server held its response")
                outcome: BaseException | None = None
                try:
                    task.result()
                except asyncio.CancelledError as e:
                    outcome = e
                except Exception as e:  # noqa: BLE001
                    outcome = e
                _check(
                    isinstance(outcome, asyncio.CancelledError),
                    f"cancelling the call surfaced {outcome!r}, not asyncio.CancelledError",
                )
                # Ending the caller is not enough: every exchange the call sent
                # must end at the server too. One left running detached (or a
                # second send of a hedge) still holds a connection, and whatever
                # the request does, past the cancel.
                closed = await loop.run_in_executor(None, state.all_held_closed, _CLOSE_WAIT_S)
                _check(closed, "cancelling the call left the request open at the server")
            finally:
                state.release.set()

        async def write_redirect() -> None:
            failures: list[str] = []
            for method, path, status in _WRITE_REDIRECTS:
                landed, sent = state.count(_LANDED_PATH), state.count(path)
                answer: object = None
                error: BaseException | None = None
                try:
                    answer = await executor.execute(_write_redirect_request(base, method, path))
                except Exception as e:  # noqa: BLE001
                    error = e
                failures += _write_redirect_failures(
                    method, status, answer, error, state.count(path) - sent, state.count(_LANDED_PATH) - landed
                )
            counting = _CountingAsync(executor)
            client = AsyncClient(executor=counting, config=_config(base)).for_account(str(_WRITE_REDIRECT_ACCOUNT))
            landed, sent = state.count(_LANDED_PATH), state.count(_WRITE_REDIRECT_CLIENT_PATH)
            failure: BaseException | None = None
            try:
                await client.projects.update(project_id=_WRITE_REDIRECT_ACCOUNT, name="redirected")
            except Exception as e:  # noqa: BLE001
                failure = e
            failures += _client_write_redirect_failures(
                failure,
                counting.calls,
                state.count(_WRITE_REDIRECT_CLIENT_PATH) - sent,
                state.count(_LANDED_PATH) - landed,
            )
            _check_none(failures)

        async def error_keeps_stored() -> None:
            recorder = _AsyncStoredBodyRecorder(executor)
            projects = account(recorder).projects

            async def read(options: RequestOptions) -> tuple[object, BaseException | None]:
                try:
                    return await projects.get(project_id=_STORED_PROJECT, request_options=options), None
                except Exception as e:  # noqa: BLE001
                    return None, e

            async def cached_read() -> _CachedRead:
                return _cached_read(*await read(_cache_only()), recorder.body)

            try:
                failures = _first_read_failures(*await read(_network_only()))
                stores = _stores(await cached_read(), failures)
                for status in _FAILING_STATUSES:
                    state.failing_status = status
                    failures += _failing_read_failures(status, (await read(_network_only()))[1])
                    failures += _after_failure_failures(status, await cached_read(), stores)
            finally:
                state.failing_status = None
            _check_none(failures)

        async def redirected_read_whole() -> None:
            failures: list[str] = []
            for read in range(1, _DOWNLOAD_READS + 1):
                answer: object = None
                error: BaseException | None = None
                try:
                    answer = await executor.execute(_download_request(base))
                except Exception as e:  # noqa: BLE001
                    error = e
                failures += _download_read_failures(f"{base}{_DOWNLOAD_PATH}", read, answer, error)
            _check_none(failures)

        results.append(await run("sends-as-given", sends))
        results.append(await run("statuses-pass-through", statuses))
        results.append(await run("non-idempotent-once", once))
        results.append(await run("write-redirect-not-followed", write_redirect))
        results.append(await run("cache-miss", cache_miss))

        async def revalidation() -> None:
            client = account(executor)
            for read in ("first", "second"):
                try:
                    project = await client.projects.get(project_id=_ETAG_PROJECT)
                except BasecampError as e:
                    raise _Failed(
                        f"the {read} read raised {e.code} (HTTP {e.http_status}); an executor that sends "
                        "If-None-Match must answer a 304 with its stored 200"
                    ) from None
                _check(project.get("name") == "revalidated", f"the {read} read came back {project!r}")
            for which in ("first", "second"):
                before = len(state.sent(_PROBE_PATH))
                _check_revalidated(state, which, before, await executor.execute(_get(base, _PROBE_PATH)))

        results.append(await run("revalidation", revalidation))
        results.append(await run("error-keeps-stored", error_keeps_stored))
        results.append(await run("redirected-read-whole", redirected_read_whole))
        results.append(await run("streaming-body", streaming))

        async def errors_pass_through() -> None:
            # The suite's executor, not the app's: this checks the SDK side
            # of the seam, the version the app links.
            thrown = _SuiteError("errors-pass-through")
            surfaced: BaseException | None = None
            try:
                await account(_ThrowingAsync(thrown)).projects.get(project_id=_CACHE_PROJECT)
            except Exception as e:  # noqa: BLE001
                surfaced = e
            _check_passed_through(thrown, surfaced)

        async def read_your_writes() -> None:
            # One client throughout: the token lives in its jar.
            projects = account(executor).projects
            try:
                await projects.update(project_id=_RYW_PROJECT, name="Updated")
            except BasecampError as e:
                raise _Failed(f"the update failed: {e.code} (HTTP {e.http_status})") from None
            project: object = None
            error: BaseException | None = None
            try:
                project = await projects.get(project_id=_RYW_PROJECT)
            except Exception as e:  # noqa: BLE001
                error = e
            failures = _ryw_read_failures(state, project, error)
            miss: BaseException | None = None
            try:
                await projects.get(project_id=_RYW_PROJECT, request_options=_cache_only())
            except Exception as e:  # noqa: BLE001
                miss = e
            _check_none(_ryw_cache_only_failures(miss, failures))

        async def late_304() -> None:
            state.late_reset()

            async def cached() -> _LateRead:
                try:
                    return _late_read(await executor.execute(_late_get(base, "only-if-cached")), None)
                except Exception as e:  # noqa: BLE001
                    return _late_read(None, e)

            # Version 1, stored by a plain read.
            await executor.execute(_late_get(base))
            if not _late_stores(await cached()):
                return  # it stores nothing: no store to overwrite
            a: asyncio.Future[Any] | None = None
            b: asyncio.Future[Any] | None = None
            try:
                # A: the read whose 304 arrives late, a task of its own.
                state.late_arm(True)
                a = asyncio.ensure_future(executor.execute(_late_get(base, "no-cache")))
                a.add_done_callback(_retrieved)
                deadline = time.monotonic() + _LATE_WAIT_S
                while not (state.late_held.is_set() or a.done()) and time.monotonic() < deadline:
                    await asyncio.sleep(0.01)
                state.late_arm(False)
                if not state.late_held.is_set():
                    _check(a.done(), _late_neither())
                    return  # it sent no If-None-Match for version 1: nothing comes back late

                # B: version 2, under another ETag, stored while A's 304 is held.
                state.late_answer(2)
                b = asyncio.ensure_future(executor.execute(_late_get(base, "no-cache")))
                b.add_done_callback(_retrieved)
                done, _ = await asyncio.wait({b}, timeout=_LATE_WAIT_S)
                if not done:
                    # B waits on A (one connection, or coalesced reads): no newer entry can land first.
                    state.late_release.set()
                    await asyncio.wait({a, b}, timeout=_LATE_WAIT_S)
                    return
                if await cached() != ("hit", "2"):
                    return  # B's 200 was not stored: nothing newer for A's 304 to overwrite
                if a.done():
                    return  # A ended before its reply (its own timeout): no 304 comes back late

                state.late_release.set()
                done, _ = await asyncio.wait({a}, timeout=_LATE_WAIT_S)
                _check(bool(done), _late_unanswered())
                if a.cancelled():
                    failures = _late_answer_failures(None, asyncio.CancelledError())
                else:
                    failures = _late_answer_failures(a.result() if a.exception() is None else None, a.exception())
                failures += _late_after_failures(await cached())
                _check_none(failures)
            finally:
                state.late_arm(False)
                state.late_release.set()
                left = {t for t in (a, b) if t is not None and not t.done()}
                if left:
                    await asyncio.wait(left, timeout=_LATE_WAIT_S)
                for task in left:
                    task.cancel()  # no call outlives the case

        results.append(await run("cancellation", cancellation))
        results.append(await run("read-your-writes", read_your_writes))

        async def fresh_after_store() -> None:
            await _drive_async(_fresh_after_store(base, state), executor.execute)

        results.append(await run("fresh-after-store", fresh_after_store))
        results.append(await run("late-304", late_304))
        results.append(await run("errors-pass-through", errors_pass_through))
    return ExecutorConformanceReport(tuple(results))


__all__ = [
    "CASES",
    "CaseResult",
    "ExecutorConformanceReport",
    "NOT_APPLICABLE",
    "FAILED",
    "PASSED",
    "run_executor_conformance",
    "run_executor_conformance_async",
]
