from __future__ import annotations

from collections.abc import Iterator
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
        items: This page's items, decoded as the walking method decodes them.
        next: The continuation for the following page: an absolute URL string,
            safe to persist as is and hand back later. Opaque: its form may
            change, and only the ``*_page`` method of the operation that
            produced it should read it. ``None`` on the last page.
        total_count: The ``X-Total-Count`` header as an integer, or ``None``
            when the response carried none (unlike ``ListMeta.total_count``,
            which reports an absent header as ``0``).
    """

    items: list[T] = field(default_factory=list)
    next: str | None = None
    total_count: int | None = None

    @property
    def has_next(self) -> bool:
        """Whether a following page exists, i.e. ``next`` is set."""
        return self.next is not None

    def __iter__(self) -> Iterator[T]:
        return iter(self.items)

    def __len__(self) -> int:
        return len(self.items)


def validate_continuation(continuation: str, base_url: str) -> None:
    """Refuse a continuation that is not an absolute URL on the configured origin.

    A continuation is caller-held input: a persisted one is whatever the
    caller's storage holds. It must parse as an absolute URL (scheme and host)
    and share the configured base URL's origin, or credentials would be sent
    where the client was not configured to send them. Raises ``UsageError``
    before any request is made.
    """
    try:
        parsed = httpx.URL(continuation)
    except (httpx.InvalidURL, TypeError) as e:
        raise UsageError(f"Invalid page continuation: {_security.truncate(str(continuation))}") from e
    if not parsed.scheme or not parsed.host:
        raise UsageError(f"Page continuation must be an absolute URL: {_security.truncate(continuation)}")
    if not _security.same_origin(continuation, base_url):
        raise UsageError(
            f"Page continuation origin does not match configured base URL: {_security.truncate(continuation)}"
        )


def next_page_url(link_header: str | None, request_url: str) -> str | None:
    """The absolute URL of the page after the one ``request_url`` answered, or None.

    The one next-link step every walk and page read shares: parse
    ``rel="next"``, resolve it against the request URL, and refuse a target
    off that URL's origin rather than drop it.
    """
    raw = parse_next_link(link_header)
    if not raw:
        return None
    resolved = _security.resolve_url(request_url, raw)
    if not _security.same_origin(resolved, request_url):
        raise ApiError(f"Pagination Link header points to different origin: {_security.truncate(resolved)}")
    return resolved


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


def parse_optional_total_count(headers: dict[str, str]) -> int | None:
    """Parse X-Total-Count header, returning None when it is missing or not an integer."""
    value = headers.get("X-Total-Count") or headers.get("x-total-count")
    if value is None:
        return None
    try:
        return int(value)
    except (ValueError, TypeError):
        return None


def parse_total_count(headers: dict[str, str]) -> int:
    """Parse X-Total-Count header, returning 0 if missing."""
    value = headers.get("X-Total-Count") or headers.get("x-total-count") or ""
    try:
        return int(value)
    except (ValueError, TypeError):
        return 0
