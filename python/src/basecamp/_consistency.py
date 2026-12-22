"""Read-your-writes tokens and idempotency keys (SPEC section 13).

One ``Consistency`` per client, shared by its account clients: the jar of
``Fresh-After`` tokens its writes earned, and what the client knows about its
API origin's handling of ``Idempotency-Key`` (unknown, honoured or not
honoured). Both live in memory only and are safe
to use from threads (``Client``) and tasks (``AsyncClient``): every critical
section is a few list operations under a ``threading.Lock``, with nothing
awaited inside it.

Every stack the SDK sends through calls in here: the default stack
(``_http.py``, ``_async_http.py``) on each attempt it builds, and the executor
stack (``_executor_http.py``) on each request it hands an app executor. The
default executor's own engine, run under a client, gets no ``Consistency``: the
client above it already attached and will capture, so the request is sent as
given and its response returned unchanged.
"""

from __future__ import annotations

import contextlib
import contextvars
import os
import re
import threading
import time
import uuid
from collections.abc import Callable, Mapping
from dataclasses import dataclass
from typing import Any
from urllib.parse import urlsplit

import httpx

from basecamp.errors import (
    IDEMPOTENCY_IN_PROGRESS,
    IDEMPOTENCY_UNSUPPORTED,
    BasecampError,
    NetworkError,
    NotConfirmedError,
    UsageError,
    error_body_code,
    only_if_cached,
)

#: SPEC Appendix A.
FRESH_AFTER_TTL = 15.0
FRESH_AFTER_MAX_TOKENS = 4
FRESH_AFTER_MAX_TOKEN_LENGTH = 512
FRESH_AFTER_MAX_HEADER_BYTES = 2048

FRESHNESS_AUTOMATIC = "automatic"
FRESHNESS_REQUIRE = "require"
FRESHNESS_OMIT = "omit"
_MODES = frozenset({FRESHNESS_AUTOMATIC, FRESHNESS_REQUIRE, FRESHNESS_OMIT})

_TOKEN = re.compile(rf"[A-Za-z0-9._-]{{1,{FRESH_AFTER_MAX_TOKEN_LENGTH}}}")


_READ_METHODS = frozenset({"GET", "HEAD"})


def is_token(value: object) -> bool:
    """Whether ``value`` is one whole token of the ``Fresh-After`` grammar."""
    return isinstance(value, str) and _TOKEN.fullmatch(value) is not None


def mint_idempotency_key(
    *, clock: Callable[[], float] | None = None, random_bytes: Callable[[int], bytes] | None = None
) -> str:
    """A lowercase version 7 UUID (RFC 9562) as a structured-field string: ``"0190f3c2-7b1e-7…"``.

    The first 48 bits are the Unix time in milliseconds read from ``clock``
    (``time.time`` unless a test gives its own), then the version, 12 random
    bits, the variant and 62 more random bits, all read from ``random_bytes``.
    """
    ms = int((clock or time.time)() * 1000) & 0xFFFF_FFFF_FFFF
    b = bytearray(ms.to_bytes(6, "big") + (random_bytes or os.urandom)(10))
    b[6] = (b[6] & 0x0F) | 0x70
    b[8] = (b[8] & 0x3F) | 0x80
    return f'"{uuid.UUID(bytes=bytes(b))}"'


def freshness_mode(options: Any) -> str:
    """The call's freshness mode; anything that is not one of the three is ``automatic``."""
    mode = getattr(options, "freshness", None) if options is not None else None
    return mode if isinstance(mode, str) and mode in _MODES else FRESHNESS_AUTOMATIC


def header(headers: Mapping[str, str] | Any, name: str) -> str | None:
    """One header from a mapping, matched case-insensitively (httpx.Headers or a dict)."""
    if headers is None:
        return None
    getter = getattr(headers, "get", None)
    if hasattr(headers, "multi_items"):
        # httpx.Headers: already case-insensitive, and joins repeats with ", ".
        return getter(name) if getter else None
    lower = name.lower()
    for key, value in headers.items():
        if key.lower() == lower:
            return value
    return None


def is_read(method: str) -> bool:
    return method.upper() in _READ_METHODS


def not_confirmed(
    response_headers: Any, status: int, *, cache_only: bool = False, on_origin: bool = True
) -> NotConfirmedError | None:
    """The ``require`` verdict on a read that mapped to success: None when fresh.

    A cache-only read always fails: a store cannot confirm anything, whatever
    header it kept. So does a response from off the API origin (a read
    redirected elsewhere): it is ``unknown`` even if it says ``fresh``, since
    only the API origin's answer is judged (SPEC section 13 "Capture").
    """
    value = None if cache_only or not on_origin else header(response_headers, "freshness")
    if value == "fresh":
        return None
    freshness = value if value == "stale" else "unknown"
    return NotConfirmedError(freshness=freshness, http_status=status)


def cache_only_request(method: str, headers: Any) -> bool:
    """The one cache-only verdict: a GET or HEAD whose ``Cache-Control`` carries ``only-if-cached``.

    Only a read can be answered from a store (SPEC section 13). A write that
    carries the directive still goes to the origin, and the directive still
    goes out unchanged: its answer captures its token and tells key support
    like any other. Every consumer reads this, on the default and executor
    paths alike: attach, capture, key support and the ``require`` check.
    """
    return is_read(method) and only_if_cached(header(headers, "cache-control"))


def cache_only(method: str, options: Any) -> bool:
    """Whether the caller asked for a cache-only read (a GET or HEAD with ``Cache-Control: only-if-cached``)."""
    headers = getattr(options, "headers", None) if options is not None else None
    return bool(headers) and cache_only_request(method, headers)


def sent_cache_only(request: httpx.Request) -> bool:
    """Whether the request as sent is cache-only: its ``Cache-Control`` after ``configure`` ran.

    The one verdict every consumer reads (token capture, key support, the
    ``require`` check), whether the caller's headers or a ``configure`` hook
    put ``only-if-cached`` there. ``cache_only(method, options)`` only decides
    what the jar attaches before the hook runs.
    """
    return cache_only_request(request.method, request.headers)


def require_fresh(method: str, response: Any, options: Any, *, cache_only: bool, on_origin: bool = True) -> None:
    """SPEC section 13 ``require``: a read that mapped to success must carry ``Freshness: fresh``.

    Called once per response that is the call's (each page of a walk), after
    the retry loop: the SDK never resends a read that was not confirmed.
    ``cache_only``: the request as sent was cache-only (``sent_cache_only``).
    """
    if freshness_mode(options) == FRESHNESS_REQUIRE and is_read(method):
        error = not_confirmed(response.headers, response.status_code, cache_only=cache_only, on_origin=on_origin)
        if error is not None:
            raise error


@dataclass(frozen=True)
class Outgoing:
    """What the jar put on one request: the header value, or None."""

    value: str | None


class FreshAfterJar:
    """The client's ``Fresh-After`` tokens (SPEC section 13 "The jar").

    ``client.fresh_after``: ``tokens()``, ``absorb(token)``, ``clear()``, for
    traffic the SDK does not send. Each entry is ``(token, received_at)``;
    ``received_at`` is read from ``clock`` (``time.monotonic`` unless a test
    gives its own). A newer token never replaces an older
    one: a token names only the writes its minting primary had made, so after a
    failover it need not cover a write an older token names.
    """

    def __init__(self, *, clock: Callable[[], float] | None = None) -> None:
        self._clock = clock or time.monotonic
        self._lock = threading.Lock()
        # Oldest first: (token, received_at).
        self._entries: list[tuple[str, float]] = []

    def tokens(self) -> list[str]:
        """The live tokens, oldest first."""
        with self._lock:
            self._expire()
            return [token for token, _ in self._entries]

    def absorb(self, token: str) -> None:
        """Adds a token received elsewhere, as if it arrived now."""
        if not is_token(token):
            raise UsageError(
                "fresh_after.absorb takes one Fresh-After token: 1 to "
                f"{FRESH_AFTER_MAX_TOKEN_LENGTH} characters of A-Z, a-z, 0-9, '.', '_' or '-'"
            )
        with self._lock:
            self._add(token)

    def clear(self) -> None:
        """Drops every entry."""
        with self._lock:
            self._entries.clear()

    def __repr__(self) -> str:
        # Tokens are opaque server state, not credentials, but nothing needs
        # them in a log line: only the count is shown.
        with self._lock:
            return f"FreshAfterJar(entries={len(self._entries)})"

    # -- the SDK's side ---------------------------------------------------------

    def outgoing(self) -> Outgoing:
        """The live tokens as a request's ``Fresh-After``, oldest first, within the byte cap."""
        with self._lock:
            self._expire()
            entries = list(self._entries)
        # Leave the oldest off until the joined value fits.
        while entries and len(", ".join(t for t, _ in entries).encode("ascii")) > FRESH_AFTER_MAX_HEADER_BYTES:
            entries.pop(0)
        if not entries:
            return Outgoing(None)
        return Outgoing(", ".join(t for t, _ in entries))

    def capture(self, response_headers: Any) -> None:
        """Reads a response's ``Fresh-After`` into the jar (SPEC section 13 "Capture")."""
        token = header(response_headers, "fresh-after")
        if not is_token(token):
            return
        with self._lock:
            self._add(token)  # type: ignore[arg-type]

    def _add(self, token: str) -> None:
        # Caller holds the lock.
        self._entries = [e for e in self._entries if e[0] != token]
        self._entries.append((token, self._clock()))
        while len(self._entries) > FRESH_AFTER_MAX_TOKENS:
            self._entries.pop(0)
        self._expire()

    def _expire(self) -> None:
        # Caller holds the lock.
        now = self._clock()
        self._entries = [e for e in self._entries if now - e[1] < FRESH_AFTER_TTL]


#: Support states for the client's API origin (SPEC section 13 "Support, per origin").
SUPPORT_UNKNOWN = "unknown"
SUPPORT_HONOURED = "honoured"
SUPPORT_NOT_HONOURED = "not_honoured"


class Consistency:
    """The jar and the API origin's key support of one client and its account clients."""

    def __init__(self, *, clock: Callable[[], float] | None = None) -> None:
        self.jar = FreshAfterJar(clock=clock)
        self._lock = threading.Lock()
        self._support = SUPPORT_UNKNOWN

    # -- read-your-writes -------------------------------------------------------

    def attach(
        self,
        method: str,
        headers: dict[str, str],
        options: Any,
        *,
        cache_only: bool,
        on_origin: bool,
    ) -> Outgoing | None:
        """Sets ``Fresh-After`` (and ``Cache-Control: no-cache``) on a read when a token is live.

        ``headers`` holds the SDK's own headers; the caller's go on after, so a
        caller's ``Fresh-After`` or ``Cache-Control`` replaces these. Returns
        what was carried, or None when the request is not one the jar touches.
        A request the jar does not touch captures nothing either (a cache-only
        read, one off the API origin); a write still captures.
        """
        if not on_origin or cache_only:
            return None
        if not is_read(method):
            return Outgoing(None)
        if freshness_mode(options) == FRESHNESS_OMIT:
            return Outgoing(None)
        out = self.jar.outgoing()
        if out.value is not None:
            headers["Fresh-After"] = out.value
            if header(headers, "cache-control") is None:
                headers["Cache-Control"] = "no-cache"
        return out

    def received(self, outgoing: Outgoing | None, response_headers: Any) -> None:
        """Captures a response's token.

        The support probe captures nothing: only its headers' word on keys counts.
        """
        if outgoing is None or PROBING.get():
            return
        self.jar.capture(response_headers)

    # -- idempotency keys -------------------------------------------------------

    @property
    def support(self) -> str:
        """``unknown``, ``honoured`` or ``not_honoured``: what the API origin said last."""
        with self._lock:
            return self._support

    def honoured(self) -> bool:
        return self.support == SUPPORT_HONOURED

    def support_unknown(self) -> bool:
        return self.support == SUPPORT_UNKNOWN

    def observe(self, status: int, response_headers: Any, *, revalidated: bool = False) -> None:
        """Reads one API-origin response, to any request, at any status.

        ``Idempotency-Key-Honored: ?1`` makes the origin honoured; a 2xx without
        it makes it not honoured. Nothing else changes it. A 2xx an executor's
        cache revalidated (``revalidated``) is read as the 304 it was, which
        replays an old response's headers and withdraws nothing.
        """
        if advertises_keys(response_headers):
            state = SUPPORT_HONOURED
        elif 200 <= status < 300 and not revalidated:
            state = SUPPORT_NOT_HONOURED
        else:
            return
        with self._lock:
            self._support = state


def advertises_keys(response_headers: Any) -> bool:
    """``Idempotency-Key-Honored: ?1``, the structured-field true, exactly once.

    httpx joins a repeated header with ``", "``, so a repeat is not ``?1``.
    """
    value = header(response_headers, "idempotency-key-honored")
    return value is not None and value.strip() == "?1"


#: Set while the client sends its support probe: that GET is sent once and
#: captures no token. A context variable, so it holds across ``await`` within
#: the probing task and reaches no other thread or task.
PROBING: contextvars.ContextVar[bool] = contextvars.ContextVar("basecamp_idempotency_probe", default=False)


class KeyedCall:
    """One call of a POST operation that is not idempotent (SPEC section 13).

    ``key`` is the caller's ``Idempotency-Key`` or one minted at the call's
    first send, outside the retry and 401 replay loops, so every attempt
    carries it. ``minted`` says which. ``probed`` holds "at most one probe per
    call"; ``resent`` marks the one keyless request a refused minted key is
    resent as, which is never retried itself. ``sent`` is the key the call's
    last request to go out carried: None until one goes out, and None again
    once the keyless resend has.
    """

    __slots__ = ("key", "minted", "probed", "resent", "sent")

    def __init__(self, key: str, *, minted: bool) -> None:
        self.key = key
        self.minted = minted
        self.probed = False
        self.resent = False
        self.sent: str | None = None

    @property
    def sending(self) -> str | None:
        """The key the next request carries: none once the call resent without it."""
        return None if self.resent else self.key

    def refused_unsupported(self, error: BasecampError) -> bool:
        """A 400 ``idempotency_unsupported`` refusing the key the SDK minted.

        A caller's key fails as any 400.
        """
        if not self.minted or self.resent or error.http_status != 400:
            return False
        return response_code(error) == IDEMPOTENCY_UNSUPPORTED


def keyed_post(method: str, operation: str | None, op_meta: Mapping[str, Any] | None) -> bool:
    """Whether a request carries an ``Idempotency-Key``: a POST of a generated, non-idempotent operation."""
    return method.upper() == "POST" and bool(operation) and not bool((op_meta or {}).get("idempotent", False))


def caller_key(options: Any) -> str | None:
    """The caller's ``Idempotency-Key`` header (already validated by ``RequestOptions``)."""
    headers = getattr(options, "headers", None) if options is not None else None
    return header(headers, "idempotency-key") if headers else None


def keyed_call(options: Any) -> KeyedCall:
    """A keyed create's call state: the caller's key, or one minted now."""
    given = caller_key(options)
    return KeyedCall(given, minted=False) if given else KeyedCall(mint_idempotency_key(), minted=True)


def response_code(error: BasecampError) -> str | None:
    """The error body's top-level ``code`` of the response ``error`` was mapped from."""
    response = getattr(error, "_basecamp_response", None)
    if response is None:
        return None
    try:
        return error_body_code(response.content)
    except Exception:  # noqa: BLE001 - a body that cannot be read carries no code
        return None


def in_progress(error: BasecampError) -> bool:
    """The 409 a server answers while the key's first attempt is still running; any other 409 is final."""
    return error.http_status == 409 and response_code(error) == IDEMPOTENCY_IN_PROGRESS


#: Set on a ``NetworkError`` whose request never reached the wire: a failed
#: lookup, a refused or timed-out connect, no pooled connection free.
UNSENT_ATTR = "_basecamp_unsent"


def lost_response(error: BasecampError) -> bool:
    """Whether a keyed create's failure is a lost response, the one failure that probes.

    A network error once the request may have been sent (a reset, a read
    timeout), not one that failed to connect. Every status is an answer, a
    500, 502 or 504 included: an honoured origin resends only its retry
    block's statuses, so a probe after one could lead to no resend. A lost
    response is what an honoured origin always resends.
    """
    return isinstance(error, NetworkError) and not getattr(error, UNSENT_ATTR, False)


#: Transport failures raised before the request reached the wire: a failed
#: lookup or a refused connect (ConnectError), a connect that timed out, no
#: pooled connection free. Nothing was sent, so nothing can have committed.
_UNSENT = (httpx.ConnectError, httpx.ConnectTimeout, httpx.PoolTimeout)


def keyed_network_error(error: NetworkError, cause: BaseException, idempotency_key: str | None) -> None:
    """A keyed create's transport failure (SPEC section 13 "The key on an ambiguous failure").

    It carries the key it sent, and is not retryable: a blind resend to a
    server that does not honour keys is the duplicate the key exists to
    prevent. Whether it reached the wire decides whether it can probe.
    """
    setattr(error, UNSENT_ATTR, isinstance(cause, _UNSENT))
    if idempotency_key is None:
        return
    error.idempotency_key = idempotency_key
    error.retryable = False


def key_handed_error(error: BasecampError, request: Any, op_meta: Mapping[str, Any] | None) -> None:
    """The default executor's error for a create that went out with a key and got no answer.

    Set once its retry loop is done, which reads ``retryable``: an app executor
    wrapping it sees the error before the client above does, and a retryable
    one would have it send the create twice (SPEC section 13 "The key on an
    ambiguous failure"). Only the request's own transport failure: a token
    endpoint's is the auth strategy's.
    """
    key = header(request.headers, "idempotency-key")
    if key is not None and hasattr(error, UNSENT_ATTR) and keyed_post(request.method, request.operation_id, op_meta):
        error.idempotency_key = key
        error.retryable = False


#: Where a response carries the key of the keyed create it answered (None on
#: every other response, the keyless resend's included).
_KEY_EXTENSION = "basecamp.idempotency_key"


def mark_key(response: httpx.Response, idempotency_key: str | None) -> None:
    """Records on a response the key its request was sent with as a keyed create, or None.

    Set by the request path that knows it (the key it sent), never read back
    from the request's headers: a caller's ``Idempotency-Key`` on an
    idempotent POST makes no keyed create.
    """
    response.extensions[_KEY_EXTENSION] = idempotency_key


def carry_key(error: Exception, response: Any) -> None:
    """A keyed create's answer that fails to decode carries the key its request sent.

    SPEC section 13 "The key on an ambiguous failure": the create may have
    committed, so the caller needs the key to resend by hand. The error keeps
    its type (a decoder's own error stays one); only the key is added. Nothing
    here probes or resends.
    """
    extensions = getattr(response, "extensions", None)
    key = extensions.get(_KEY_EXTENSION) if isinstance(extensions, Mapping) else None
    if key is None:
        return
    if isinstance(error, BasecampError):
        if error.idempotency_key is None:
            error.idempotency_key = key
        return
    with contextlib.suppress(AttributeError, TypeError):
        setattr(error, "idempotency_key", key)  # noqa: B010 - not a declared member of a foreign error


def account_of(url: str, base_url: str) -> str | None:
    """The account a generated request addresses: the first path segment under the API origin's own path."""
    try:
        path = urlsplit(url).path
        base_path = urlsplit(base_url).path.rstrip("/")
    except ValueError:
        return None
    if not path.startswith(base_path + "/"):
        return None
    account = path[len(base_path) + 1 :].split("/", 1)[0]
    return account if account.isascii() and account.isdigit() else None


__all__ = [
    "FRESHNESS_AUTOMATIC",
    "FRESHNESS_OMIT",
    "FRESHNESS_REQUIRE",
    "FRESH_AFTER_MAX_HEADER_BYTES",
    "FRESH_AFTER_MAX_TOKENS",
    "FRESH_AFTER_MAX_TOKEN_LENGTH",
    "FRESH_AFTER_TTL",
    "Consistency",
    "FreshAfterJar",
]
