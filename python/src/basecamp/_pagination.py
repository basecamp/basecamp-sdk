from __future__ import annotations

import re
from collections.abc import Iterable, Iterator
from dataclasses import dataclass, field
from typing import Generic, TypeVar

import httpx

from basecamp import _security
from basecamp.errors import ApiError, UsageError

T = TypeVar("T")


@dataclass(frozen=True)
class ListMeta:
    total_count: int = 0
    truncated: bool = False


class ListResult(list[T]):
    """A list with pagination metadata."""

    meta: ListMeta

    def __init__(self, items: list[T], meta: ListMeta | None = None):
        super().__init__(items)
        self.meta = meta or ListMeta()

    def __repr__(self) -> str:
        return f"ListResult({list.__repr__(self)}, meta={self.meta!r})"


@dataclass(frozen=True)
class Page(Generic[T]):
    """One page of a link-paginated list, read by a ``*_page`` method (SPEC section 8, Single-Page Reads).

    Each ``*_page`` method sends exactly one request and never follows the
    ``Link`` header itself. To read the page after this one, pass ``next``
    back as the same method's ``continuation`` argument.

    Attributes:
        items: This page's items, decoded as the walking method decodes them,
            as a tuple: a page is a value, so its items cannot be changed
            through it. A page is truthy even with no items, since an empty
            page can still carry a ``next``.
        next: The continuation for the following page: an absolute URL string,
            safe to persist as is and hand back later. Opaque: its form may
            change, and only the ``*_page`` method of the operation that
            produced it should read it. ``None`` on the last page.
        total_count: The ``X-Total-Count`` header as an integer, or ``None``
            when the response carried none (unlike ``ListMeta.total_count``,
            which reports an absent header as ``0``).
    """

    items: tuple[T, ...] = field(default_factory=tuple)
    next: str | None = None
    total_count: int | None = None

    def __init__(self, items: Iterable[T] = (), next: str | None = None, total_count: int | None = None) -> None:
        object.__setattr__(self, "items", tuple(items))
        object.__setattr__(self, "next", next)
        object.__setattr__(self, "total_count", total_count)

    @property
    def has_next(self) -> bool:
        """Whether a following page exists, i.e. ``next`` is set."""
        return self.next is not None

    def __iter__(self) -> Iterator[T]:
        return iter(self.items)


def validate_continuation(continuation: str, base_url: str, first_url: str) -> None:
    """Refuse a continuation that is not an absolute URL on the configured origin, on this call's path.

    A continuation is caller-held input: a persisted one is whatever the
    caller's storage holds. It must parse as an absolute URL (scheme and host)
    and share the configured base URL's origin, or credentials would be sent
    where the client was not configured to send them. Its path must also be
    ``first_url``'s, the first request this call's path parameters build
    (SPEC section 8, step 2c), so one saved from another list, operation or
    account is not read as this one. Raises ``UsageError`` before any
    request is made.
    """
    try:
        parsed = httpx.URL(continuation)
        _ = parsed.host  # decodes the IDNA host, raising on an invalid A-label
    except (httpx.InvalidURL, TypeError, ValueError) as e:
        raise UsageError(f"Invalid page continuation: {_security.truncate(str(continuation))}") from e
    if not parsed.scheme or not parsed.host:
        raise UsageError(f"Page continuation must be an absolute URL: {_security.truncate(continuation)}")
    if not _security.same_origin(continuation, base_url):
        raise UsageError(
            f"Page continuation origin does not match configured base URL: {_security.truncate(continuation)}"
        )
    # raw_path keeps percent-encoding, as step 2c compares; .path decodes it.
    path = parsed.raw_path.split(b"?", 1)[0].decode("ascii")
    expected_path = httpx.URL(first_url).raw_path.split(b"?", 1)[0].decode("ascii")
    if path != expected_path:
        raise UsageError(
            f"Page continuation is for another list: its path {_security.truncate(path)} "
            f"is not this call's {expected_path}"
        )


def require_unless_continuation(continuation: str | None, **required: object) -> None:
    """Refuse a page read missing a required query argument and given no continuation.

    A continuation carries the query of the walk it continues (SPEC section 8,
    step 2d), so a page sibling takes its required query arguments as optional
    and needs them only for the first page.
    """
    if continuation:
        return
    for name, value in required.items():
        if value is None:
            raise UsageError(f"{name} is required unless a continuation is given")


def next_page_url(link_header: str | None, response_url: str, request_url: str) -> str | None:
    """The absolute URL of the page after this one, or None.

    The one next-link step every walk and page read shares (SPEC section 8,
    Single-Page Reads, step 5): parse ``rel="next"``, resolve it against
    ``response_url`` (the URL that actually answered, after any redirect the
    transport followed), and refuse a target off ``request_url``'s origin (the
    URL the SDK chose to send: the first-page URL built from the base URL, or a
    validated continuation) rather than drop it. Checking against the request
    rather than the answering URL keeps a redirect from widening the boundary.
    """
    raw = parse_next_link(link_header)
    if not raw:
        return None
    resolved = _security.resolve_url(response_url, raw)
    if not _security.same_origin(resolved, request_url):
        raise ApiError(f"Pagination Link header points to different origin: {_security.truncate(resolved)}")
    return resolved


def answered_url(response: httpx.Response, request_url: str) -> str:
    """The URL that answered ``response``: its final URL, after any redirect the transport followed.

    Falls back to ``request_url`` for a response built without a request.
    """
    try:
        return str(response.url)
    except RuntimeError:
        return request_url


def _extract_angle_bracketed(part: str) -> str | None:
    """Return the contents of the first non-empty ``<...>`` pair.

    This is the leftmost-match semantics of ``<([^>]+)>`` in linear time. The
    regex form is quadratic on a header carrying many ``<`` with no reachable
    ``>``, because every ``<`` is retried as a start position and each scans to
    the end. Searching for ``>`` from *after* the ``<`` visits each character
    once instead.

    An empty ``<>`` is skipped rather than returned, because ``[^>]+`` requires
    at least one character — the regex would move on to the next ``<``, and so
    does this.
    """
    cursor = 0
    while True:
        start = part.find("<", cursor)
        if start < 0:
            return None
        end = part.find(">", start + 1)
        if end < 0:
            return None
        if end > start + 1:
            return part[start + 1 : end]
        cursor = start + 1


def parse_next_link(link_header: str | None) -> str | None:
    """Parse the next page URL from a Link header."""
    if not link_header:
        return None
    for part in link_header.split(","):
        part = part.strip()
        if 'rel="next"' in part:
            url = _extract_angle_bracketed(part)
            if url is not None:
                return url
    return None


def first_page_params(params: dict | None) -> dict | None:
    """The first request's query of a walk or page read: ``params`` without a ``page`` that pins nothing.

    Every walk and page sibling sends ``page`` only when it is positive
    (``selects_single_page``, SPEC section 8): 0, a negative number or a bool
    is no pin, so it is dropped rather than sent.
    """
    if not params or "page" not in params or selects_single_page(params):
        return params
    return {k: v for k, v in params.items() if k != "page"}


def selects_single_page(params: dict | None) -> bool:
    """Report whether the outgoing query pins a single page (SPEC section 8).

    A positive ``page`` is a selector, not a starting offset: the operation
    issues exactly one request and never follows ``Link: rel="next"``. The
    query parameters are the authority here — ``page`` reaches the wire only
    when the caller passed it, so reading it back needs no separate plumbing
    through every generated service method.

    ``bool`` is excluded explicitly because it subclasses ``int``: a stray
    ``page=True`` is a caller mistake, not a request for page 1.
    """
    if not params:
        return False
    page = params.get("page")
    return isinstance(page, int) and not isinstance(page, bool) and page > 0


#: A non-negative decimal integer, optionally surrounded by whitespace. ASCII
#: only: ``int()`` alone would also take a sign, ``1_000`` and non-ASCII digits.
_TOTAL_COUNT = re.compile(r"[ \t]*([0-9]+)[ \t]*")


def parse_optional_total_count(headers: dict[str, str]) -> int | None:
    """Parse X-Total-Count as a non-negative decimal integer; None when absent or anything else.

    The page reads' count (SPEC section 8, Single-Page Reads, step 6): a
    negative, signed, underscored or otherwise non-decimal value is not a
    count, so it reads as absent rather than as a number.
    """
    value = headers.get("X-Total-Count") or headers.get("x-total-count")
    if not isinstance(value, str):
        return None
    match = _TOTAL_COUNT.fullmatch(value)
    if not match:
        return None
    try:
        return int(match.group(1))
    except ValueError:
        # Past the interpreter's int string-conversion limit
        # (sys.get_int_max_str_digits): too long to be a count.
        return None


def parse_total_count(headers: dict[str, str]) -> int:
    """Parse X-Total-Count header, returning 0 if missing."""
    value = headers.get("X-Total-Count") or headers.get("x-total-count") or ""
    try:
        return int(value)
    except (ValueError, TypeError):
        return 0
