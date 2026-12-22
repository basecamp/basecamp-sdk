"""Per-call request options (SPEC section 13, "Per-Call Request Options").

An app that brings its own httpx transport (``Client(transport=...)``) often
needs to tell that transport something about one call: a cache policy, a
tracing tag, a timeout, an idempotency key. ``RequestOptions`` carries that,
unread, to the transport on every request the call makes — each retry attempt,
the replay after a 401 token refresh, every page a walk fetches.

- ``values``: an opaque mapping keyed by whatever the caller owns (ideally an
  object or constant it exported). The SDK never reads, copies, logs,
  serializes or hashes it; it only hands the whole ``RequestOptions`` to the
  transport as ``request.extensions[REQUEST_OPTIONS_EXTENSION]``.
- ``headers``: extra request headers, sent on every request the call makes.
  The SDK's own headers (Authorization, User-Agent, Accept, Content-Type) are
  refused, as are names that are not RFC 9110 tokens and values containing CR,
  LF or NUL — a ``UsageError`` raised when the options are constructed, so
  before any request is sent.
- ``configure``: an optional callable receiving the native ``httpx.Request``
  just before it is sent, after the SDK's own header decisions (auth included),
  on every attempt and every page. It may change anything but the origin, the
  method and the ``Idempotency-Key``: a hook that changes any of them is
  refused with a ``UsageError`` and that request is not sent.
- ``freshness``: the read-your-writes mode the SDK reads (SPEC section 13
  "Read-Your-Writes Tokens"): ``"automatic"`` (the default), ``"require"`` (a
  read not confirmed fresh raises ``NotConfirmedError``) or ``"omit"`` (send no
  tokens). Any other value is treated as ``"automatic"``.

A caller ``Idempotency-Key`` header is sent exactly as given, bare or quoted;
the SDK neither quotes nor unquotes it. Only a value no header can carry as a
key is refused here: an empty one, one over 257 characters, or one with a
character outside 0x20-0x7E.

Caller headers and ``configure`` apply only to API-origin requests; the
download helpers do not take request options.
"""

from __future__ import annotations

import inspect
import re
from collections.abc import Callable, Mapping
from types import MappingProxyType
from typing import Any

import httpx

from basecamp.errors import AuthError, UsageError

#: The key under which the transport finds the call's ``RequestOptions`` in
#: ``httpx.Request.extensions``. Absent when the call was made without options.
REQUEST_OPTIONS_EXTENSION = "basecamp.request_options"

# The SDK's own headers (SPEC section 13, Required Headers), lower-cased.
_OWNED_HEADERS = frozenset({"authorization", "user-agent", "accept", "content-type"})

# RFC 9110 section 5.6.2: token = 1*tchar.
_TOKEN = re.compile(r"[!#$%&'*+\-.^_`|~0-9A-Za-z]+")

# SPEC section 13 "Transport headers": framing and routing are the transport's.
# One list in every SDK, whatever httpx would let through: a stack that refuses
# one mid-send fails as a network error that is retried, and one that sends it
# lets a caller reframe or reroute the request.
_TRANSPORT_HEADERS = frozenset(
    {"host", "content-length", "transfer-encoding", "connection", "keep-alive", "upgrade", "expect", "te", "trailer"}
)

_FORBIDDEN_VALUE_CHARS = ("\r", "\n", "\0")

# SPEC section 13 "Idempotency Keys": what a header can carry as a key, 1 to 257
# characters from 0x20-0x7E (255 between a pair of quotes). Bare or quoted alike.
_IDEMPOTENCY_KEY = re.compile(r"[\x20-\x7e]{1,257}")

# What httpx and h11 will send (RFC 9110 field-value, as h11 enforces it, in
# the ASCII httpx encodes header strings with): visible characters, with
# spaces and tabs only between them. Anything else fails inside the send,
# where it would read as a network error and be retried.
_SENDABLE_VALUE = re.compile(r"(?:[\x21-\x7e](?:[\x21-\x7e \t]*[\x21-\x7e])?)?")

_EMPTY_HEADERS: Mapping[str, str] = MappingProxyType({})

#: The refusal of a credential the transport cannot send. It names no value.
UNSENDABLE_CREDENTIAL = "auth strategy set a header that is not a valid header value"


def refuse_unsendable_credentials(before: Mapping[str, str], headers: Mapping[str, str]) -> None:
    """Refuses a header value the auth strategy set that the transport cannot send.

    h11 refuses such a value with a LocalProtocolError quoting it whole, and
    httpx refuses a non-ASCII one with a UnicodeEncodeError holding it, and a
    credential is exactly what a strategy sets. So a value the strategy added
    or changed that the request options would refuse is refused here first,
    as an AuthError that names no value and has no status: nothing was sent,
    so there is no 401 to refresh on (SPEC section 12, "The secrets are a
    closed set"). Raised outside any except suite, so it keeps no context.
    """
    for name, value in headers.items():
        if isinstance(value, str) and before.get(name) != value and not _SENDABLE_VALUE.fullmatch(value):
            raise AuthError(UNSENDABLE_CREDENTIAL, hint="Check the access token or session value for a stray character")


class RequestOptions:
    """Per-call options carried, unread, to the caller's transport.

    Immutable once constructed: the headers are validated and snapshotted here,
    so nothing can change them between validation and send.
    """

    __slots__ = ("_values", "_headers", "_configure", "_freshness")

    _values: Mapping[Any, Any] | None
    _headers: Mapping[str, str]
    _configure: Callable[[httpx.Request], None] | None
    _freshness: Any

    def __init__(
        self,
        *,
        values: Mapping[Any, Any] | None = None,
        headers: Mapping[str, str] | None = None,
        configure: Callable[[httpx.Request], None] | None = None,
        freshness: Any = "automatic",
    ) -> None:
        if configure is not None and not callable(configure):
            raise UsageError("request_options configure must be callable")
        if _is_async_callable(configure):
            # It would return an un-awaited coroutine and change nothing.
            raise UsageError("request_options configure must be a plain (non-async) callable")
        object.__setattr__(self, "_values", values)
        object.__setattr__(self, "_headers", _validated_headers(headers))
        object.__setattr__(self, "_configure", configure)
        object.__setattr__(self, "_freshness", freshness)

    def __setattr__(self, name: str, value: object) -> None:
        raise AttributeError("RequestOptions is immutable")

    @property
    def values(self) -> Mapping[Any, Any]:
        """The caller's opaque values, exactly as given (never read by the SDK)."""
        return self._values if self._values is not None else MappingProxyType({})

    @property
    def headers(self) -> Mapping[str, str]:
        """The validated caller headers (a read-only snapshot)."""
        return self._headers

    @property
    def configure(self) -> Callable[[httpx.Request], None] | None:
        return self._configure

    @property
    def freshness(self) -> Any:
        """The read-your-writes mode as given; the SDK reads anything unknown as ``"automatic"``."""
        return self._freshness

    @property
    def is_empty(self) -> bool:
        # `not self._values` asks the mapping for its length, never for a value.
        return (
            not self._values
            and not self._headers
            and self._configure is None
            and self._freshness in ("automatic", None)
        )

    def __repr__(self) -> str:
        # Values are opaque: never rendered. Header values may carry secrets
        # (an API key the caller's gateway wants), so only names are shown.
        names = ", ".join(self._headers)
        configure = ", configure=..." if self._configure is not None else ""
        freshness = f", freshness={self._freshness!r}" if self._freshness not in ("automatic", None) else ""
        return f"RequestOptions(headers=[{names}], values=<opaque>{configure}{freshness})"


def _is_async_callable(configure: object) -> bool:
    # A coroutine function, or a callable instance whose __call__ is one (and
    # functools.partial of either, which inspect already unwraps).
    if configure is None:
        return False
    return inspect.iscoroutinefunction(configure) or inspect.iscoroutinefunction(type(configure).__call__)


def _validated_headers(headers: Mapping[str, str] | None) -> Mapping[str, str]:
    if headers is None:
        return _EMPTY_HEADERS
    if not isinstance(headers, Mapping):
        raise UsageError(f"request_options headers must be a mapping of name to value, not {type(headers).__name__}")
    if not headers:
        return _EMPTY_HEADERS
    snapshot: dict[str, str] = {}
    seen: dict[str, str] = {}
    for name, value in headers.items():
        if not isinstance(name, str) or not _TOKEN.fullmatch(name):
            raise UsageError(f"request_options header name is not a valid HTTP token: {name!r}")
        if name.lower() in _OWNED_HEADERS:
            raise UsageError(f"request_options may not set the SDK-owned header {name!r}")
        if name.lower() in _TRANSPORT_HEADERS:
            raise UsageError(
                f"request_options header {name!r} is managed by the HTTP transport "
                "(framing or routing) and cannot be set per call"
            )
        if name.lower() in seen:
            # HTTP header names are case-insensitive: which one wins would be
            # an accident of iteration order, so neither is chosen.
            raise UsageError(f"request_options headers {seen[name.lower()]!r} and {name!r} differ only by case")
        seen[name.lower()] = name
        if not isinstance(value, str):
            raise UsageError(f"request_options header {name!r} value must be a string")
        if any(c in value for c in _FORBIDDEN_VALUE_CHARS):
            raise UsageError(f"request_options header {name!r} value contains CR, LF or NUL")
        if not _SENDABLE_VALUE.fullmatch(value):
            raise UsageError(
                f"request_options header {name!r} value is not one HTTP can carry "
                "(a control or non-ASCII character, or leading or trailing whitespace)"
            )
        if name.lower() == "idempotency-key" and not _IDEMPOTENCY_KEY.fullmatch(value):
            # SPEC section 13 "Idempotency Keys": refused before sending, on any
            # request. The value is not echoed: a key is the caller's record id.
            raise UsageError(
                f"request_options header {name!r} must be 1 to 257 printable ASCII characters "
                "(0x20-0x7E); it is sent as given, bare or quoted"
            )
        snapshot[name] = value
    return MappingProxyType(snapshot)


def with_headers(options: RequestOptions, headers: Mapping[str, str]) -> RequestOptions:
    """A copy of the caller's options with ``headers`` in place of theirs and every other field kept.

    The one place a composite rebuilds options: a field added to
    ``RequestOptions`` is carried here or nowhere, so no composite drops one
    (``freshness`` on an edit's read was dropped that way).
    """
    return RequestOptions(
        values=options.values, headers=headers, configure=options.configure, freshness=options.freshness
    )


def effective(options: RequestOptions | None) -> RequestOptions | None:
    """The options to apply to a call's requests, or None for the empty default.

    An empty ``RequestOptions`` normalizes to None so a call made with it is
    byte-for-byte the call made without it (no extension, no hook).
    """
    if options is None:
        return None
    if not isinstance(options, RequestOptions):
        raise UsageError(f"request_options must be a RequestOptions, got {type(options).__name__}")
    return None if options.is_empty else options


def shares_client_caches(options: RequestOptions | None) -> bool:
    """Whether a call made with ``options`` may share the client's caches.

    The Campfire index recordings summaries discover through (SPEC Appendix F)
    is shared only by calls with no value, no ``configure`` and no caller
    ``Cache-Control``. An app executor can route a call to another identity on
    a value, a configure can replace the credential, and a Cache-Control
    changes what a cache beneath may answer, so a read made under any of them
    is not every caller's to reuse. Other headers share the cache. Only the
    values' length is read, never a value. Anything but a ``RequestOptions``
    or None is refused with a ``UsageError`` first, as every call refuses it.
    """
    options = effective(options)
    return options is None or (
        not options._values
        and options.configure is None
        and not any(name.lower() == "cache-control" for name in options.headers)
    )


def apply(request: httpx.Request, options: RequestOptions, *, set_headers: bool = True) -> None:
    """Attach ``options`` to one outgoing API request (SPEC section 13 order).

    Called after the SDK has built the request, owned headers included: the
    caller's headers are set (replacing a same-named header the SDK did not
    own), then ``configure`` runs, and the transport receives the request with
    the options in its extensions. A ``configure`` that moved the origin,
    changed the method, or added, removed or changed the ``Idempotency-Key``
    raises ``UsageError`` here, before the request is sent.
    """
    request.extensions[REQUEST_OPTIONS_EXTENSION] = options
    # set_headers=False: the request was built from an ExecutorRequest whose
    # headers already carry the caller's (and whatever a wrapping executor did
    # to them), so they are sent as given.
    if set_headers:
        for name, value in options.headers.items():
            request.headers[name] = value
    if options.configure is not None:
        before = _origin(request.url)
        method = request.method
        # httpx.Headers is case-insensitive; an absent key is a value too.
        key = request.headers.get("idempotency-key")
        options.configure(request)
        # configure may change anything but where the request goes: the
        # origin checks, credentials and caller headers were all decided for
        # this origin, so moving it would carry them somewhere else.
        if _origin(request.url) != before:
            raise UsageError("request_options configure may not change the request's origin (scheme, host, port)")
        # Retry eligibility and the cache were decided for this method: a
        # GET's retries applied to a write would repeat it when a response is lost.
        if not isinstance(request.method, str) or request.method.upper() != method.upper():
            raise UsageError("request_options configure may not change the request's method")
        # The Idempotency-Key is the SDK's as the method is (SPEC section 13
        # "Idempotency Keys"): every attempt, replay, page and the keyless
        # resend goes out with the key the SDK set, or none where it set none.
        if request.headers.get("idempotency-key") != key:
            raise UsageError("request_options configure may not add, remove or change the Idempotency-Key")


_DEFAULT_PORTS = {"http": 80, "https": 443}


def _origin(url: object) -> tuple[str, str, int | None]:
    # Parsing and decoding both inside the guard: httpx.URL accepts a raw
    # host whose IDNA decoding (.host) then raises UnicodeError.
    try:
        parsed = url if isinstance(url, httpx.URL) else httpx.URL(str(url))
        scheme = parsed.scheme.lower()
        host = parsed.host.lower()
        port = parsed.port
    except Exception as e:  # noqa: BLE001 - any unparseable URL is not the origin it was
        raise UsageError("request_options configure left the request with an unparseable URL") from e
    # Port 0 is a port, not "the scheme's default".
    return (scheme, host, port if port is not None else _DEFAULT_PORTS.get(scheme))
