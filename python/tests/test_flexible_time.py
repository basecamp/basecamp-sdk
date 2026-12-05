"""Schedule entry bounds: a date for an all-day entry, an instant otherwise (SPEC.md section 10)."""

from __future__ import annotations

import datetime

import pytest

from basecamp import parse_flexible_time


def test_a_full_date_reads_as_a_date():
    bound = parse_flexible_time("2026-06-08")
    assert type(bound) is datetime.date
    assert bound == datetime.date(2026, 6, 8)


@pytest.mark.parametrize(
    "text",
    ["2026-06-05T06:00:00Z", "2026-06-05T06:00:00.000Z", "2026-06-05T08:00:00+02:00", "2026-06-05T06:00:00.1234567Z"],
)
def test_a_date_time_reads_as_an_aware_instant(text):
    bound = parse_flexible_time(text)
    assert isinstance(bound, datetime.datetime)
    assert bound.tzinfo is not None
    assert bound.replace(microsecond=0) == datetime.datetime(2026, 6, 5, 6, tzinfo=datetime.UTC)


@pytest.mark.parametrize(
    "text",
    [
        "",
        "next tuesday",
        "2026-02-30",
        "2026-06-05 06:00",
        "2026-06-05T06:00:00",
        "2026-06-05T25:00:00Z",
        "2026-02-30T06:00:00Z",
        "2026-06-05T24:00:00Z",
        "2026-06-05T06:60:00Z",
        "2026-06-05T08:00:00+02:60",
        "2026-06-05T08:00:00+24:00",
        "２０２６-06-08",
    ],
)
def test_neither_form_is_an_error(text):
    with pytest.raises(ValueError):
        parse_flexible_time(text)
