"""Schedule entry bounds: a calendar date for an all-day entry, an instant otherwise.

The generated reads return the JSON as Basecamp sent it, so a bound
(``starts_at``, ``ends_at``) is a string, typed ``DateOrDateTimeString``
(SPEC.md section 10, Date/Time Fields). Send it back as that string: a date must
stay a date, because BC3 reads an instant in the account's time zone, so an
all-day bound sent as a timestamp lands on another day west of UTC. To read
which form it is, parse it here.
"""

from __future__ import annotations

import datetime
import re

__all__ = ["parse_flexible_time"]

_FULL_DATE = re.compile(r"\d{4}-\d{2}-\d{2}", re.ASCII)
# Clock and offset fields are range-checked here: fromisoformat would read
# 24:00:00 as the next midnight and fold an offset's 60 minutes into its hour.
_DATE_TIME = re.compile(
    r"\d{4}-\d{2}-\d{2}[Tt]([01]\d|2[0-3]):[0-5]\d:[0-5]\d(\.\d+)?([Zz]|[+-]([01]\d|2[0-3]):[0-5]\d)", re.ASCII
)


def parse_flexible_time(value: str) -> datetime.date | datetime.datetime:
    """Read a schedule entry bound as a ``date`` or an aware ``datetime``.

    An RFC 3339 full-date (``2026-06-01``) is a ``date``: a whole day on the
    account's calendar. An all-day entry runs from the start of its
    ``starts_at`` day to the end of its ``ends_at`` day, inclusive. An RFC 3339
    date-time is a time-zone-aware ``datetime``. Test with
    ``isinstance(x, datetime.datetime)`` first: a ``datetime`` is also a ``date``.

    Raises:
        ValueError: when the value is neither.
    """
    message = f"Expected an RFC 3339 full-date (YYYY-MM-DD) or date-time, got {value!r}"
    try:
        if _FULL_DATE.fullmatch(value):
            return datetime.date.fromisoformat(value)
        if _DATE_TIME.fullmatch(value):
            # fromisoformat takes at most six fractional digits; RFC 3339 allows more.
            text = re.sub(r"(\.\d{6})\d+", r"\1", value.upper().replace("Z", "+00:00"))
            return datetime.datetime.fromisoformat(text)
    except ValueError as error:
        raise ValueError(message) from error
    raise ValueError(message)
