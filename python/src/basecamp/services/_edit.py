"""Shared plumbing for the ``edit`` composites (todos, todolists, documents, schedule entries).

An ``edit`` GETs the record, seeds an edit object with its writable fields, lets
the ``with`` block change them, and PUTs only the fields the block assigned.
Basecamp keeps every field an update leaves out (bc3#15113), so a field the
block left alone stays as it is, even if another client changed it after the
read.

Assignment is what counts, not a change of value: ``t.content = t.content``
still sends ``content``. Mutating a value in place (``t.assignee_ids.append(5)``)
assigns nothing, so it sends nothing; assign a new value instead
(``t.assignee_ids = [*t.assignee_ids, 5]``).
"""

from __future__ import annotations

from typing import Any, ClassVar

from basecamp._person_id import parse_int64
from basecamp.errors import UsageError
from basecamp.request_options import RequestOptions


def revalidating(options: RequestOptions | None) -> RequestOptions:
    """The options for the read an ``edit`` makes before its write.

    SPEC section 18 rule 7: that read always goes to the origin. It carries the
    caller's headers, values and ``configure``, but sends
    ``Cache-Control: no-cache`` in place of any caller Cache-Control, so a cache
    beneath it (an HTTP cache under a transport, or an app executor's own)
    revalidates instead of handing the block a stale record. The write itself
    keeps the caller's options.
    """
    if options is None:
        return RequestOptions(headers={"Cache-Control": "no-cache"})
    if not isinstance(options, RequestOptions):
        raise UsageError(f"request_options must be a RequestOptions, got {type(options).__name__}")
    headers = {name: value for name, value in options.headers.items() if name.lower() != "cache-control"}
    headers["Cache-Control"] = "no-cache"
    return RequestOptions(values=options.values, headers=headers, configure=options.configure)


def as_record(read: object) -> dict[str, Any]:
    """The read as a record to seed from. A body that is not an object seeds nothing;
    the block only sees empty fields, and the PUT still sends only what it assigns."""
    return read if isinstance(read, dict) else {}


def read_ids(body: dict[str, Any], key: str) -> list[int]:
    """The ids of a read's people list (``assignees``, ``participants``), for seeding only.

    Basecamp sometimes writes a person id as a string; it is read as Go's
    ``ParseInt`` reads it (:func:`basecamp._person_id.parse_int64`), so a block
    that reassigns the list keeps that person. Anything that is not a person id
    is left out.
    """
    people = body.get(key)
    if not isinstance(people, list):
        return []
    ids: list[int] = []
    for person in people:
        raw = person.get("id") if isinstance(person, dict) else None
        if isinstance(raw, str):
            raw = parse_int64(raw)
        if isinstance(raw, int) and not isinstance(raw, bool):
            ids.append(raw)
    return ids


class TrackedEdit:
    """An edit object that records which writable fields the block assigned.

    ``_FIELDS`` names the writable fields. Seeding goes through :meth:`_seed`,
    which does not count as an assignment; every later ``obj.field = value``
    does, whatever the value.
    """

    _FIELDS: ClassVar[tuple[str, ...]] = ()
    _assigned: set[str]

    def __init__(self) -> None:
        # First, before any tracked attribute is set: __setattr__ reads it.
        object.__setattr__(self, "_assigned", set())
        self._result: Any = None
        self._completed = False

    def __setattr__(self, name: str, value: Any) -> None:
        if name in self._FIELDS:
            self._assigned.add(name)
        object.__setattr__(self, name, value)

    def _seed(self, values: dict[str, Any]) -> None:
        """Set each field from the read without marking it assigned, and forget earlier assignments."""
        for key, value in values.items():
            object.__setattr__(self, key, value)
        self._assigned.clear()

    def _assigned_fields(self) -> dict[str, Any]:
        """The fields the block assigned, by name."""
        return {key: getattr(self, key) for key in self._FIELDS if key in self._assigned}

    def _finish(self, result: Any) -> None:
        self._result = result
        self._completed = True

    @property
    def result(self) -> dict[str, Any]:
        """The written record after the ``with`` block exits cleanly, or the read if it assigned nothing."""
        if not self._completed or self._result is None:
            raise RuntimeError("edit has not completed")
        return self._result


def sends_anything(body: dict[str, Any]) -> bool:
    """Whether a partial body puts any member on the wire (``None`` is left off)."""
    return any(value is not None for value in body.values())
