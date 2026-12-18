"""Read-your-writes tokens and idempotency keys (SPEC section 13).

One ``Consistency`` per client, shared by its account clients: the jar of
``Fresh-After`` tokens its writes earned, and the set of operations a server
confirmed to honour ``Idempotency-Key``. Both live in memory only and are safe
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

import re
import threading
import time
import uuid
from collections.abc import Callable, Mapping
from dataclasses import dataclass
from typing import Any

from basecamp.errors import NotConfirmedError, UsageError, only_if_cached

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


def mint_idempotency_key() -> str:
    """A lowercase random UUID as a structured-field string: ``"0f1e…"``."""
    return f'"{uuid.uuid4()}"'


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
    freshness = value if value in ("stale", "invalid") else "unknown"
    return NotConfirmedError(freshness=freshness, http_status=status)


def cache_only(options: Any) -> bool:
    """Whether the caller asked for a cache-only read (``Cache-Control: only-if-cached``)."""
    headers = getattr(options, "headers", None) if options is not None else None
    return bool(headers) and only_if_cached(header(headers, "cache-control"))


def require_fresh(method: str, response: Any, options: Any, *, on_origin: bool = True) -> None:
    """SPEC section 13 ``require``: a read that mapped to success must carry ``Freshness: fresh``.

    Called once per response that is the call's (each page of a walk), after
    the retry loop: the SDK never resends a read that was not confirmed.
    """
    if freshness_mode(options) == FRESHNESS_REQUIRE and is_read(method):
        error = not_confirmed(
            response.headers, response.status_code, cache_only=cache_only(options), on_origin=on_origin
        )
        if error is not None:
            raise error


@dataclass(frozen=True)
class Outgoing:
    """What the jar put on one request: the header value, the entries it carried, and N."""

    value: str | None
    carried: tuple[int, ...]
    mark: int


class FreshAfterJar:
    """The client's ``Fresh-After`` tokens (SPEC section 13 "The jar").

    ``client.fresh_after``: ``tokens()``, ``absorb(token)``, ``clear()``, for
    traffic the SDK does not send. Each entry is ``(token, received_at,
    index)``; ``received_at`` is read from ``clock`` (``time.monotonic`` unless
    a test gives its own).
    """

    def __init__(self, *, clock: Callable[[], float] | None = None) -> None:
        self._clock = clock or time.monotonic
        self._lock = threading.Lock()
        # Oldest first: (token, received_at, index).
        self._entries: list[tuple[str, float, int]] = []
        self._received = 0

    def tokens(self) -> list[str]:
        """The live tokens, oldest first."""
        with self._lock:
            self._expire()
            return [token for token, _, _ in self._entries]

    def absorb(self, token: str) -> None:
        """Adds a token received elsewhere, as if it arrived now. It supersedes nothing."""
        if not is_token(token):
            raise UsageError(
                "fresh_after.absorb takes one Fresh-After token: 1 to "
                f"{FRESH_AFTER_MAX_TOKEN_LENGTH} characters of A-Z, a-z, 0-9, '.', '_' or '-'"
            )
        with self._lock:
            self._add(token, supersede_below=None)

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

    def mark(self) -> int:
        """N: how many tokens the jar has ever received, read when a request is built."""
        with self._lock:
            return self._received

    def outgoing(self) -> Outgoing:
        """The live tokens as a request's ``Fresh-After``, oldest first, within the byte cap."""
        with self._lock:
            mark = self._received
            self._expire()
            entries = list(self._entries)
        # Leave the oldest off until the joined value fits.
        while entries and len(", ".join(t for t, _, _ in entries).encode("ascii")) > FRESH_AFTER_MAX_HEADER_BYTES:
            entries.pop(0)
        if not entries:
            return Outgoing(None, (), mark)
        return Outgoing(", ".join(t for t, _, _ in entries), tuple(i for _, _, i in entries), mark)

    def capture(self, response_headers: Any, mark: int) -> None:
        """Reads a response's ``Fresh-After``: a request built when the jar had received ``mark``."""
        token = header(response_headers, "fresh-after")
        if not is_token(token):
            return
        with self._lock:
            self._add(token, supersede_below=mark)  # type: ignore[arg-type]

    def drop(self, indexes: tuple[int, ...]) -> None:
        """Drops the entries one request carried (its answer was ``Freshness: invalid``)."""
        if not indexes:
            return
        gone = set(indexes)
        with self._lock:
            self._entries = [e for e in self._entries if e[2] not in gone]

    def _add(self, token: str, *, supersede_below: int | None) -> None:
        # Caller holds the lock.
        if supersede_below is not None:
            self._entries = [e for e in self._entries if e[2] >= supersede_below and e[0] != token]
        else:
            self._entries = [e for e in self._entries if e[0] != token]
        self._entries.append((token, self._clock(), self._received))
        self._received += 1
        while len(self._entries) > FRESH_AFTER_MAX_TOKENS:
            self._entries.pop(0)
        self._expire()

    def _expire(self) -> None:
        # Caller holds the lock.
        now = self._clock()
        self._entries = [e for e in self._entries if now - e[1] < FRESH_AFTER_TTL]


class Consistency:
    """The jar and the confirmed operations of one client and its account clients."""

    def __init__(self, *, clock: Callable[[], float] | None = None) -> None:
        self.jar = FreshAfterJar(clock=clock)
        self._lock = threading.Lock()
        self._confirmed: set[str] = set()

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
            return Outgoing(None, (), self.jar.mark())
        if freshness_mode(options) == FRESHNESS_OMIT:
            return Outgoing(None, (), self.jar.mark())
        out = self.jar.outgoing()
        if out.value is not None:
            headers["Fresh-After"] = out.value
            if header(headers, "cache-control") is None:
                headers["Cache-Control"] = "no-cache"
        return out

    def received(self, outgoing: Outgoing | None, response_headers: Any) -> None:
        """Captures a response's token, and drops what the request carried on ``invalid``."""
        if outgoing is None:
            return
        if outgoing.carried and header(response_headers, "freshness") == "invalid":
            self.jar.drop(outgoing.carried)
        self.jar.capture(response_headers, outgoing.mark)

    # -- idempotency keys -------------------------------------------------------

    def confirmed(self, operation: str | None) -> bool:
        if not operation:
            return False
        with self._lock:
            return operation in self._confirmed

    def confirm(self, operation: str | None, sent_key: str | None, response_headers: Any) -> None:
        """Adds ``operation`` when a keyed request's response says the server honours the key."""
        if operation and confirms(sent_key, response_headers):
            with self._lock:
                self._confirmed.add(operation)


def confirms(sent_key: str | None, response_headers: Any) -> bool:
    """An exact echo of the key sent, or ``Idempotency-Key-Honored: ?1``."""
    if not sent_key:
        return False
    return (
        header(response_headers, "idempotency-key") == sent_key
        or header(response_headers, "idempotency-key-honored") == "?1"
    )


def keyed_post(method: str, operation: str | None, op_meta: Mapping[str, Any] | None) -> bool:
    """Whether a request carries an ``Idempotency-Key``: a POST of a generated, non-idempotent operation."""
    return method.upper() == "POST" and bool(operation) and not bool((op_meta or {}).get("idempotent", False))


def caller_key(options: Any) -> str | None:
    """The caller's ``Idempotency-Key`` header (already validated by ``RequestOptions``)."""
    headers = getattr(options, "headers", None) if options is not None else None
    return header(headers, "idempotency-key") if headers else None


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
