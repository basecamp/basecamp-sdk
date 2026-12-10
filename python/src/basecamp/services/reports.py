"""Reports service with the merged upcoming schedule (SPEC.md section 18, "Merged Upcoming Schedule").

``GetUpcomingSchedule`` and ``GetMyUpcomingSchedule`` answer three arrays:
``schedule_entries`` (entries without a recurrence),
``recurring_schedule_entry_occurrences`` (one element per occurrence of a
repeating entry in the window) and ``assignables``. bc3 sorts each array on
its own, so a caller that reads only ``schedule_entries`` loses every
repeating event, and one that concatenates the two gets a list out of start
order. ``upcoming_merged`` and ``my_upcoming_schedule_merged`` answer the
entries and occurrences as one list, the way bc3's own web calendar endpoint
does, in bc3's upcoming-first order (``Recording::Scheduled#upcoming_first_key``).

This is hand-written composition over the generated services (AGENTS.md;
SPEC.md section 18). Each composite makes exactly the one generated read, with
the caller's request options and cache policy unchanged (rule 7, a read-only
composite), and mints no operation identity: hooks see that read under its own
name (rule 3). The raw ``upcoming`` and ``get_my_upcoming_schedule`` keep
their names and their wire-shaped answers.
"""

from __future__ import annotations

import datetime
import re
from typing import Any

from basecamp._decoding import decoded_envelope_array, decoded_object, decoded_string
from basecamp._security import truncate
from basecamp.errors import ApiError, UsageError
from basecamp.flexible_time import parse_flexible_time
from basecamp.generated.services.reports import AsyncReportsService as _GeneratedAsyncReportsService
from basecamp.generated.services.reports import ReportsService as _GeneratedReportsService
from basecamp.request_options import RequestOptions

__all__ = ["AsyncReportsService", "ReportsService"]

_FULL_DATE = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", re.ASCII)


def _window_start(value: object) -> datetime.date:
    """Read ``window_starts_on`` as a real calendar date, or refuse it as usage.

    The merge reads the window's start to tell what started before it, so it
    needs the start as a date. Only ``YYYY-MM-DD`` is accepted: ``fromisoformat``
    alone would also take ``20260601`` and week dates, and the ASCII
    ``fullmatch`` refuses a trailing newline that ``$`` would admit.
    """
    if isinstance(value, str) and _FULL_DATE.fullmatch(value):
        try:
            return datetime.date.fromisoformat(value)
        except ValueError:
            pass
    raise UsageError(
        f"window_starts_on must be a YYYY-MM-DD calendar date, got {value!r}",
        hint="Pass the window's first day as YYYY-MM-DD, e.g. 2026-06-01.",
    )


def _instant(starts_at: Any, what: str) -> datetime.datetime:
    """``starts_at`` as an aware UTC instant; a bare date is midnight UTC that day.

    bc3 reads a bare date with ``in_time_zone`` on the API host, which renders
    in UTC. A value that is neither a date nor a timestamp is a decode error.
    """
    text = decoded_string(starts_at, what)
    try:
        parsed = parse_flexible_time(text)
        if isinstance(parsed, datetime.datetime):
            return parsed.astimezone(datetime.UTC)
    except (ValueError, OverflowError):
        # Not chained: the parser's message repeats the raw value, unbounded.
        raise ApiError(truncate(f"{what} is neither a date nor a timestamp: {text!r}")) from None
    return datetime.datetime(parsed.year, parsed.month, parsed.day, tzinfo=datetime.UTC)


def _entry_id(value: Any, what: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int):
        raise ApiError(f"{what} was not an integer: {type(value).__name__}")
    return value


def _merged(envelope: Any, window_start: datetime.date) -> dict[str, Any]:
    """Merge the read's entries and occurrences in bc3's upcoming-first order.

    The key, built eagerly per element so a malformed one fails the call rather
    than the sort:

    1. whether the UTC calendar date of ``starts_at`` is before the window's
       start (those sort after all that are not);
    2. ``starts_at`` as an instant;
    3. ``id``, ascending;
    4. position in the read: ``schedule_entries`` first, then the occurrences,
       each in wire order. It makes the order total whatever the sort's stability.
    """
    body = decoded_object(envelope, "the upcoming schedule")
    # bc3 renders all three arrays every time, so an absent or null one is a
    # malformed body, not an empty list (SPEC §6).
    entries = decoded_envelope_array(body, "schedule_entries", "the upcoming schedule")
    occurrences = decoded_envelope_array(body, "recurring_schedule_entry_occurrences", "the upcoming schedule")
    assignables = decoded_envelope_array(body, "assignables", "the upcoming schedule")

    keyed: list[tuple[tuple[int, datetime.datetime, int, int], dict[str, Any]]] = []
    for position, (array, element) in enumerate(
        [("schedule_entries", e) for e in entries] + [("recurring_schedule_entry_occurrences", o) for o in occurrences]
    ):
        what = f"{array} element"
        item = decoded_object(element, what)
        instant = _instant(item.get("starts_at"), f"{what} starts_at")
        started_before = 1 if instant.date() < window_start else 0
        keyed.append(((started_before, instant, _entry_id(item.get("id"), f"{what} id"), position), item))

    keyed.sort(key=lambda pair: pair[0])
    return {"schedule_entries": [item for _, item in keyed], "assignables": assignables}


class ReportsService(_GeneratedReportsService):
    """Reports service with ``upcoming_merged`` and ``my_upcoming_schedule_merged``
    on top of the generated surface (``upcoming``, ``get_my_upcoming_schedule``, ...)."""

    def upcoming_merged(
        self, *, window_starts_on: str, window_ends_on: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """The upcoming schedule with its entries and recurring occurrences as one list.

        Makes the one generated ``upcoming`` read (``GetUpcomingSchedule``) with
        ``request_options`` passed through unchanged, and answers
        ``{"schedule_entries": [...], "assignables": [...]}``: ``schedule_entries``
        is the read's ``schedule_entries`` and
        ``recurring_schedule_entry_occurrences`` merged, each element the dict
        the read decoded; ``assignables`` is the read's own, in wire order.

        Order is bc3's upcoming-first key (``Recording::Scheduled#upcoming_first_key``):
        elements whose ``starts_at`` falls on a UTC date before
        ``window_starts_on`` sort after the rest; then ``starts_at`` as an
        instant (a bare date is midnight UTC); then ``id``; then position in
        the read, entries before occurrences.

        Nothing is deduplicated: every occurrence of one repeating entry carries
        that entry's ``id``, so an element's identity is ``id`` with
        ``starts_at``, never ``id`` alone.

        Raises:
            UsageError: ``window_starts_on`` is not a ``YYYY-MM-DD`` calendar
                date, before any request. ``window_ends_on`` is the server's to judge.
            ApiError: a ``starts_at`` that is neither a date nor a timestamp.
            BasecampError: the read's own error, unchanged.
        """
        window_start = _window_start(window_starts_on)
        return _merged(
            self.upcoming(
                window_starts_on=window_starts_on, window_ends_on=window_ends_on, request_options=request_options
            ),
            window_start,
        )

    def my_upcoming_schedule_merged(
        self, *, window_starts_on: str, window_ends_on: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """The current person's upcoming schedule with entries and occurrences as one list.

        Exactly :meth:`upcoming_merged`, over the generated
        ``get_my_upcoming_schedule`` read (``GetMyUpcomingSchedule``): one
        request with ``request_options`` unchanged, the two entry arrays merged
        in bc3's upcoming-first order (``Recording::Scheduled#upcoming_first_key``),
        ``assignables`` untouched. No dedupe: identity is ``id`` with
        ``starts_at``. A ``window_starts_on`` that is not ``YYYY-MM-DD`` raises
        :class:`UsageError` before any request.
        """
        window_start = _window_start(window_starts_on)
        return _merged(
            self.get_my_upcoming_schedule(
                window_starts_on=window_starts_on, window_ends_on=window_ends_on, request_options=request_options
            ),
            window_start,
        )


class AsyncReportsService(_GeneratedAsyncReportsService):
    """Async reports service with ``upcoming_merged`` and ``my_upcoming_schedule_merged``."""

    async def upcoming_merged(
        self, *, window_starts_on: str, window_ends_on: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Async twin of :meth:`ReportsService.upcoming_merged`: one ``upcoming`` read,
        entries and recurring occurrences merged in bc3's upcoming-first order
        (``Recording::Scheduled#upcoming_first_key``), no dedupe (identity is
        ``id`` with ``starts_at``), and a ``window_starts_on`` that is not
        ``YYYY-MM-DD`` refused as :class:`UsageError` before any request."""
        window_start = _window_start(window_starts_on)
        return _merged(
            await self.upcoming(
                window_starts_on=window_starts_on, window_ends_on=window_ends_on, request_options=request_options
            ),
            window_start,
        )

    async def my_upcoming_schedule_merged(
        self, *, window_starts_on: str, window_ends_on: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Async twin of :meth:`ReportsService.my_upcoming_schedule_merged`: one
        ``get_my_upcoming_schedule`` read, merged in bc3's upcoming-first order
        (``Recording::Scheduled#upcoming_first_key``), no dedupe (identity is
        ``id`` with ``starts_at``), and a ``window_starts_on`` that is not
        ``YYYY-MM-DD`` refused as :class:`UsageError` before any request."""
        window_start = _window_start(window_starts_on)
        return _merged(
            await self.get_my_upcoming_schedule(
                window_starts_on=window_starts_on, window_ends_on=window_ends_on, request_options=request_options
            ),
            window_start,
        )
