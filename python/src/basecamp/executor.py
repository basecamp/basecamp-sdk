"""The request executor seam (SPEC section 13, "Request Executor").

An app with a network runtime of its own -- a disk cache, an auth layer that
refreshes and replays, a retry policy tuned per method, several signed-in
identities -- cannot hand that runtime to the SDK as an httpx transport: a
transport sits *below* the SDK's retry and auth loop, so the two policies stack.
A **request executor** sits above it. Generated operations describe the request
as an :class:`ExecutorRequest`; the executor decides how to send it and returns
an :class:`ExecutorResponse`.

Give one to ``Client(executor=...)`` (an object with a sync ``execute``) or
``AsyncClient(executor=...)`` (an object with ``async def execute``). The SDK then
steps aside entirely: no auth, no retry, no redirect policy, one ``execute`` per
call (per page of a walk), whatever comes back. It still builds the request,
validates the caller's headers, maps the response (SPEC section 6), decodes it,
follows a walk's next links and fires the hooks.

What the executor raises reaches the caller as it raised it, the same instance,
unwrapped (SPEC section 13): its errors are the app's. Only the outcomes the SDK
acts on are translated -- :class:`ExecutorCacheMiss` to ``cache_miss``,
:class:`ExecutorTimeout` to a retryable ``network`` error -- and a
:class:`basecamp.BasecampError` (a wrapped default executor's verdict) passes as
itself. A download's first hop is the exception: any other error there is the
fixed ``network`` error, since the executor's may render the signed URL
(SPEC section 9).

:class:`basecamp.DefaultExecutor` / :class:`basecamp.AsyncDefaultExecutor` are
today's stack (auth and 401 refresh-and-replay, retry, the httpx transport
beneath it) as an executor, for an app that wants to wrap it rather than
replace it.
"""

from __future__ import annotations

import os
from collections.abc import AsyncIterator, Callable, Iterator, Mapping
from dataclasses import dataclass, field
from types import MappingProxyType
from typing import Any, Protocol, runtime_checkable

from basecamp.errors import UsageError
from basecamp.hooks import OperationInfo, safe_hook
from basecamp.request_options import RequestOptions

#: Bytes read from a file or yielded per slice of an in-memory body.
CHUNK_SIZE = 64 * 1024

_BYTES = "bytes"
_FILE = "file"
_STREAM = "stream"


class ExecutorCacheMiss(Exception):  # noqa: N818 - the SPEC's outcome name
    """Raised by an executor for an only-if-cached request it cannot answer.

    The client maps it to :class:`basecamp.CacheMissError` (``cache_miss``, not
    retryable, no ``http_status``).
    """


class ExecutorTimeout(Exception):  # noqa: N818 - the SPEC's outcome name
    """Raised by an executor that gave up waiting.

    The client maps it to a retryable ``network`` error; the SDK never resends.
    """


class RequestBody:
    """A request body an executor sends: bytes, a file, or a stream factory.

    The raw-body uploads (``attachments.create``, ``campfires.create_upload``)
    take one as ``body=``, so a large upload is never held in memory:

    - ``RequestBody.from_bytes(data)``
    - ``RequestBody.from_file(path)`` -- opened afresh for every send, its length
      read from the file system when not given
    - ``RequestBody.from_stream(open, length=...)`` -- ``open`` is called once per
      send and returns an iterable of ``bytes`` (or, on the async client, an
      async iterable). It may be called again for a resend, so it must start
      over each time.

    ``on_progress(sent, total)`` is called as the body is read through
    :meth:`chunks` / :meth:`achunks`; ``total`` is the length when known, else
    ``None``. JSON bodies reach an executor as bytes.
    """

    __slots__ = ("_kind", "_data", "_path", "_open", "_content_type", "_length", "_on_progress", "_rereadable")

    def __init__(
        self,
        source: bytes | bytearray | memoryview | str | os.PathLike[str] | Callable[[], Any],
        *,
        content_type: str | None = None,
        length: int | None = None,
        on_progress: Callable[[int, int | None], None] | None = None,
    ) -> None:
        if isinstance(source, bytes | bytearray | memoryview):
            kind, data, path, opener = _BYTES, bytes(source), None, None
        elif isinstance(source, str | os.PathLike):
            kind, data, path, opener = _FILE, None, os.fspath(source), None
        elif callable(source):
            kind, data, path, opener = _STREAM, None, None, source
        else:
            raise UsageError(
                "RequestBody source must be bytes, a file path, or a callable returning an iterable of bytes"
            )
        if length is not None and (isinstance(length, bool) or not isinstance(length, int) or length < 0):
            raise UsageError("RequestBody length must be a non-negative integer")
        if kind == _BYTES and length is not None and length != len(data or b""):
            raise UsageError("RequestBody length does not match the bytes given")
        if content_type is not None and (not isinstance(content_type, str) or any(c in content_type for c in "\r\n\0")):
            raise UsageError("RequestBody content_type must be a string without CR, LF or NUL")
        if on_progress is not None and not callable(on_progress):
            raise UsageError("RequestBody on_progress must be callable")
        self._kind = kind
        self._data = data
        self._path = path
        self._open = opener
        self._content_type = content_type
        self._length = length
        self._on_progress = on_progress
        # False only for a stream that can be opened once (a caller's handle that
        # cannot seek): it is sent once, never resent (SPEC section 18).
        self._rereadable = True

    @classmethod
    def from_bytes(
        cls,
        data: bytes | bytearray | memoryview,
        *,
        content_type: str | None = None,
        on_progress: Callable[[int, int | None], None] | None = None,
    ) -> RequestBody:
        if not isinstance(data, bytes | bytearray | memoryview):
            raise UsageError("RequestBody.from_bytes needs bytes")
        return cls(data, content_type=content_type, on_progress=on_progress)

    @classmethod
    def from_file(
        cls,
        path: str | os.PathLike[str],
        *,
        content_type: str | None = None,
        length: int | None = None,
        on_progress: Callable[[int, int | None], None] | None = None,
    ) -> RequestBody:
        if not isinstance(path, str | os.PathLike):
            raise UsageError("RequestBody.from_file needs a path")
        return cls(path, content_type=content_type, length=length, on_progress=on_progress)

    @classmethod
    def from_stream(
        cls,
        open: Callable[[], Any],  # noqa: A002 - the SPEC's name for the factory
        *,
        content_type: str | None = None,
        length: int | None = None,
        on_progress: Callable[[int, int | None], None] | None = None,
    ) -> RequestBody:
        if not callable(open):
            raise UsageError("RequestBody.from_stream needs a callable that opens the stream")
        return cls(open, content_type=content_type, length=length, on_progress=on_progress)

    @property
    def kind(self) -> str:
        """``"bytes"``, ``"file"`` or ``"stream"``."""
        return self._kind

    @property
    def content_type(self) -> str | None:
        return self._content_type

    @property
    def data(self) -> bytes | None:
        """The bytes of a bytes body, else ``None``."""
        return self._data

    @property
    def path(self) -> str | None:
        """The path of a file body, else ``None``."""
        return self._path

    @property
    def opener(self) -> Callable[[], Any] | None:
        """The factory of a stream body, else ``None``."""
        return self._open

    @property
    def on_progress(self) -> Callable[[int, int | None], None] | None:
        return self._on_progress

    @property
    def length(self) -> int | None:
        """Bytes, when known: given, the bytes' length, or the file's size now."""
        if self._length is not None:
            return self._length
        if self._kind == _BYTES:
            return len(self._data or b"")
        if self._kind == _FILE:
            try:
                return os.stat(self._path or "").st_size
            except OSError:
                return None
        return None

    def with_content_type(self, content_type: str) -> RequestBody:
        """A copy carrying ``content_type`` (the same source, opened afresh)."""
        if not isinstance(content_type, str) or any(c in content_type for c in "\r\n\0"):
            raise UsageError("RequestBody content_type must be a string without CR, LF or NUL")
        copy = self._copy()
        copy._content_type = content_type
        return copy

    def _sent_once(self) -> RequestBody:
        """A copy that is sent once and never resent: its stream can be opened once."""
        copy = self._copy()
        copy._rereadable = False
        return copy

    @staticmethod
    def _sends_once(body: object) -> bool:
        """Whether ``body`` is a RequestBody that can be sent only once."""
        return isinstance(body, RequestBody) and not body._rereadable

    def _copy(self) -> RequestBody:
        copy = RequestBody.__new__(RequestBody)
        for name in RequestBody.__slots__:
            object.__setattr__(copy, name, getattr(self, name))
        return copy

    def _report(self, sent: int, total: int | None) -> None:
        if self._on_progress is not None:
            # Progress is the caller's UI; a failing callback must not fail the
            # upload mid-send, where it would read as a network error.
            safe_hook(self._on_progress, sent, total)

    def chunks(self) -> Iterator[bytes]:
        """Open the body afresh and yield it, reporting progress as it goes."""
        total = self.length
        sent = 0
        for chunk in self._raw_chunks():
            if not chunk:
                continue
            sent += len(chunk)
            yield chunk
            self._report(sent, total)
        if sent == 0:
            self._report(0, total)

    async def achunks(self) -> AsyncIterator[bytes]:
        """The async twin of :meth:`chunks`; a stream may yield sync or async."""
        total = self.length
        sent = 0
        if self._kind != _STREAM:
            for chunk in self._raw_chunks():
                sent += len(chunk)
                yield chunk
                self._report(sent, total)
            if sent == 0:
                self._report(0, total)
            return
        # The stream is the SDK's: it opened it, so it closes it, sent or abandoned.
        stream = self._call_open()
        try:
            if hasattr(stream, "__aiter__"):
                async for chunk in stream:
                    chunk = _checked_chunk(chunk)
                    if not chunk:
                        continue
                    sent += len(chunk)
                    yield chunk
                    self._report(sent, total)
            else:
                for chunk in _checked_iter(stream):
                    if not chunk:
                        continue
                    sent += len(chunk)
                    yield chunk
                    self._report(sent, total)
            if sent == 0:
                self._report(0, total)
        finally:
            await _aclose(stream)

    def read(self) -> bytes:
        """The whole body in memory (no progress reported)."""
        if self._kind == _BYTES:
            return self._data or b""
        return b"".join(self._raw_chunks())

    def _call_open(self) -> Any:
        if self._open is None:
            raise UsageError("RequestBody has no stream factory")
        return self._open()

    def _raw_chunks(self) -> Iterator[bytes]:
        if self._kind == _BYTES:
            data = self._data or b""
            for start in range(0, len(data), CHUNK_SIZE):
                yield data[start : start + CHUNK_SIZE]
        elif self._kind == _FILE:
            with open(self._path or "", "rb") as f:
                while chunk := f.read(CHUNK_SIZE):
                    yield chunk
        else:
            # The stream is the SDK's: it opened it, so it closes it, sent or abandoned.
            stream = self._call_open()
            try:
                if hasattr(stream, "__aiter__") and not hasattr(stream, "__iter__"):
                    raise UsageError("RequestBody stream yields asynchronously; use it with AsyncClient")
                yield from _checked_iter(stream)
            finally:
                _close(stream)

    def __repr__(self) -> str:
        return f"RequestBody(kind={self._kind!r}, content_type={self._content_type!r}, length={self.length!r})"


def _close(stream: Any) -> None:
    close = getattr(stream, "close", None)
    if callable(close):
        close()


async def _aclose(stream: Any) -> None:
    aclose = getattr(stream, "aclose", None)
    if callable(aclose):
        await aclose()
    else:
        _close(stream)


def _checked_chunk(chunk: object) -> bytes:
    if isinstance(chunk, bytes | bytearray | memoryview):
        return bytes(chunk)
    raise UsageError(f"RequestBody stream yielded {type(chunk).__name__}, not bytes")


def _checked_iter(stream: Any) -> Iterator[bytes]:
    if isinstance(stream, bytes | bytearray | memoryview):
        yield bytes(stream)
        return
    try:
        iterator = iter(stream)
    except TypeError as e:
        raise UsageError("RequestBody stream factory must return an iterable of bytes") from e
    for chunk in iterator:
        yield _checked_chunk(chunk)


@dataclass(frozen=True)
class RetryPolicy:
    """An operation's own retry policy (SPEC section 7), read-only.

    What the default executor would do with this request, for an executor that
    wants to retry the same way: up to ``max_attempts`` sends (1 when the
    operation is not retry-eligible), on a status in ``retry_on`` or a
    network error, waiting ``base_delay_ms`` grown by ``backoff``
    ("exponential", "linear" or "constant"); a ``Retry-After`` at a retried
    status replaces the computed delay, and one past
    ``RETRY_AFTER_CEILING_SECONDS`` (60) ends the retries. Under an app executor the SDK itself
    never retries, and does not check what the executor did with this.
    """

    max_attempts: int = 1
    retry_on: frozenset[int] = frozenset()
    base_delay_ms: int = 1000
    backoff: str = "exponential"


@dataclass(frozen=True)
class ExecutorRequest:
    """What one call (one page of a walk) asks an executor to send.

    ``headers`` are User-Agent, Accept, Content-Type and the caller's validated
    headers -- never Authorization: the executor authenticates. ``url`` is
    absolute, with the query. ``idempotent`` says whether a resend after a lost
    answer is safe (GET, HEAD, PUT, DELETE, or an operation marked idempotent).
    ``request_options`` are the call's options, values untouched.
    ``retry_policy`` is the operation's own retry policy (see :class:`RetryPolicy`).

    ``headers`` is the complete set: an executor SETS each one, replacing any
    value its own stack would add under the same name (an interceptor that
    appends a User-Agent or Accept doubles the header). It may add headers the
    request does not carry, such as Authorization.
    """

    method: str
    url: str
    headers: Mapping[str, str]
    body: RequestBody | None = None
    idempotent: bool = False
    operation: OperationInfo | None = None
    #: The Smithy operationId (``"GetTodo"``); ``OperationInfo.operation`` is the
    #: Python method name.
    operation_id: str | None = None
    request_options: RequestOptions = field(default_factory=RequestOptions)
    #: The operation's own retry policy; the SDK never retries under an app executor.
    #: The SDK always sets it. Left ``None`` on a request built by hand, the
    #: default executor applies the operation's declared policy (SPEC section 13);
    #: to send once, give ``RetryPolicy(max_attempts=1)``.
    retry_policy: RetryPolicy | None = None

    def __post_init__(self) -> None:
        if not isinstance(self.headers, MappingProxyType):
            object.__setattr__(self, "headers", MappingProxyType(dict(self.headers)))


@dataclass(frozen=True)
class ExecutorResponse:
    """The final response an executor got, whatever its status.

    ``headers`` may be a mapping or a list of ``(name, value)`` pairs. ``url`` is
    where the final response came from, when the executor followed a redirect.

    ``not_modified`` says the response is a revalidation (SPEC section 13,
    "Revalidated responses"): the executor's cache sent validators, the origin
    answered this request 304, and this is the stored 200. Set it only then --
    not for a response the cache served without asking the origin -- since set
    wrongly it hides a change. The client reads it only on a GET answered 2xx,
    and reports it to the request hooks as ``RequestResult.from_cache``.
    """

    status: int
    headers: Mapping[str, str] | list[tuple[str, str]] = field(default_factory=dict)
    body: bytes = b""
    url: str | None = None
    #: The origin answered this request 304 and this is the cache's stored 200.
    not_modified: bool = False


def supports_upload_progress(executor: object) -> bool:
    """Whether an executor declares that it calls a body's ``on_progress``.

    Upload progress is a declared capability: an executor sets a
    ``supports_upload_progress = True`` attribute when it reports progress as
    bytes go out. Absent, it is False, and nothing may assume ``on_progress``
    fires: show an indeterminate state instead.
    """
    return getattr(executor, "supports_upload_progress", False) is True


@runtime_checkable
class RequestExecutor(Protocol):
    """What ``Client(executor=...)`` takes.

    Optionally, ``supports_upload_progress = True`` declares that it calls a
    body's ``on_progress`` (see :func:`supports_upload_progress`).
    """

    def execute(self, request: ExecutorRequest) -> ExecutorResponse: ...


@runtime_checkable
class AsyncRequestExecutor(Protocol):
    """What ``AsyncClient(executor=...)`` takes."""

    async def execute(self, request: ExecutorRequest) -> ExecutorResponse: ...
