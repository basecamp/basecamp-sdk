"""Schedules service: ``update_entry`` sends what it is given, ``edit_entry`` what it assigns.

Basecamp keeps every field an entry update leaves out (bc3#15113): an omitted
field is unchanged, and ``""``, ``[]`` or ``False`` clears it. So
``update_entry`` is a GET, only to refuse a recurring entry, and then one PUT
of exactly the fields its caller set; ``edit_entry`` is a GET and then a PUT
of the fields its ``with`` block assigned. ``replace_entry`` still writes the whole writable state, sending
``""`` for an unset summary or description and ``False`` for an unset
``all_day``; ``participant_ids``, ``url`` and ``highlighted`` stay off its wire
unless set, and Basecamp keeps them.

``notify`` is a send directive, not entry state: it is sent only when the
caller passes or assigns ``True``, and in an edit only beside a field the
block assigned (on its own it sends no PUT). Sending it makes Basecamp
recompute a drafted entry's subscribers. Basecamp acts on the key's presence,
not its value, so ``False`` is never sent.

On write, ``url`` is the entry's join link. The response spells it ``join_url``:
the entry's ``url`` is its own Basecamp API URL. ``edit_entry`` seeds ``url``
from ``join_url``.

**Non-recurring entries only.** Basecamp's ``ensure_non_recurring_event``
302-redirects both the GET and the PUT of a recurring entry to one of its
occurrences, and the SDK follows no redirect of a write (SPEC section 13,
"Redirect Handling"). So both composites read the entry first, revalidating,
and refuse a read carrying a ``recurrence_schedule``, or another entry's id
(what a transport that follows the GET's redirect returns), with a
``UsageError`` before any PUT; read one occurrence with
``get_entry_occurrence``. Nothing from ``update_entry``'s read is written.

Both write through the generated ``_replace_entry_partial``, so hooks observe
``get_entry`` and then ``replace_entry``.
"""

from __future__ import annotations

from typing import Any

from basecamp.errors import UsageError
from basecamp.generated.services.schedules import (
    AsyncSchedulesService as _GeneratedAsyncSchedulesService,
)
from basecamp.generated.services.schedules import SchedulesService as _GeneratedSchedulesService
from basecamp.request_options import RequestOptions
from basecamp.services._edit import TrackedEdit, as_record, read_ids, revalidating


def _rendered_id(value: Any) -> str:
    """Name a read's id in a message only when it is an integer, never a raw value."""
    return f"entry {value}" if isinstance(value, int) and not isinstance(value, bool) else "no numeric id"


def _refuse_another_entrys_read(entry_id: int, body: dict[str, Any], method: str = "edit_entry") -> None:
    """Stop ``update_entry`` or ``edit_entry`` when its read is not ``entry_id``'s own.

    A recurring entry's GET, followed to one of its occurrences, carries that
    occurrence's fields and a ``recurrence_schedule``; a read answering for
    another id was not addressed by this call. Basecamp would redirect the PUT
    of a recurring entry, which surfaces as an unexplained redirect, so both
    composites refuse here, before the block runs or any PUT is sent.
    """
    # Recurrence first: the occurrence renders its own id, so a recurring
    # entry's read fails both checks and is named for what it is.
    if body.get("recurrence_schedule") is not None:
        raise UsageError(
            f"Schedule entry {entry_id} recurs; {method} serves non-recurring entries only",
            hint="Read one occurrence with get_entry_occurrence, and change it with replace_entry_occurrence.",
        )
    if str(body.get("id")) != str(entry_id):
        raise UsageError(
            f"The read of schedule entry {entry_id} answered for {_rendered_id(body.get('id'))}; "
            f"{method} writes only the entry it read",
            hint="Use update_entry or replace_entry to write the entry without a read.",
        )


def _directed(body: dict[str, Any]) -> dict[str, Any]:
    """The assigned fields with ``notify`` sent only when true.

    Basecamp acts on the key's presence, not its value, so a ``False`` must
    stay off the wire like ``None``.
    """
    return {**body, "notify": True} if body.get("notify") else {k: v for k, v in body.items() if k != "notify"}


class _ScheduleEntryEditBase(TrackedEdit):
    """The edit object a :meth:`SchedulesService.edit_entry` block changes.

    It starts with the entry's ``summary``, ``starts_at``, ``ends_at``,
    ``description``, ``all_day``, ``participant_ids`` (from ``participants``),
    ``url`` (from ``join_url``) and ``highlighted`` from the read, and
    ``notify`` as ``False``.

    The PUT sends only the fields the block assigns. That is keyed on the
    assignment, not on a comparison: ``entry.url = entry.url`` sends the join
    link. Clear a field by assigning ``""``, ``[]`` or ``False``. Assigning
    ``None`` sends nothing for that field. Changing ``participant_ids`` in
    place (``entry.participant_ids.append(5)``) counts as assigning it.
    """

    _DIRECTIVES = ("notify",)
    _FIELDS = (
        "summary",
        "starts_at",
        "ends_at",
        "description",
        "participant_ids",
        "all_day",
        "notify",
        "url",
        "highlighted",
    )

    summary: str
    starts_at: str
    ends_at: str
    description: str
    all_day: bool
    participant_ids: list[int]
    url: str
    highlighted: bool
    notify: bool

    def __init__(self, entry_id: int, request_options: RequestOptions | None) -> None:
        super().__init__()
        self._entry_id = entry_id
        self._request_options = request_options
        self._read: Any = None

    def _load(self, entry: object) -> None:
        record = as_record(entry)
        _refuse_another_entrys_read(self._entry_id, record)
        self._read = entry
        self._seed(
            {
                "summary": record.get("summary") or "",
                "starts_at": record.get("starts_at") or "",
                "ends_at": record.get("ends_at") or "",
                "description": record.get("description") or "",
                "all_day": record.get("all_day") is True,
                "participant_ids": read_ids(record, "participants"),
                "url": record.get("join_url") or "",
                "highlighted": record.get("highlighted") is True,
                # A send directive: never read back.
                "notify": False,
            }
        )


class ScheduleEntryEdit(_ScheduleEntryEditBase):
    """Context manager returned by :meth:`SchedulesService.edit_entry`.

    Entering the block GETs the entry. Exiting cleanly PUTs the fields the
    block assigned, or nothing if it assigned none. If the block raises,
    nothing is written.
    """

    def __init__(self, service: SchedulesService, entry_id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(entry_id, request_options)
        self._service = service

    def __enter__(self) -> ScheduleEntryEdit:
        self._load(
            self._service.get_entry(entry_id=self._entry_id, request_options=revalidating(self._request_options))
        )
        return self

    def __exit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = _directed(self._assigned_fields())
            self._finish(
                self._service._replace_entry_partial(
                    entry_id=self._entry_id, request_options=self._request_options, **body
                )
                if self._writes(body)
                else self._read
            )


class AsyncScheduleEntryEdit(_ScheduleEntryEditBase):
    """Async twin of :class:`ScheduleEntryEdit`, for ``async with``."""

    def __init__(
        self, service: AsyncSchedulesService, entry_id: int, request_options: RequestOptions | None = None
    ) -> None:
        super().__init__(entry_id, request_options)
        self._service = service

    async def __aenter__(self) -> AsyncScheduleEntryEdit:
        self._load(
            await self._service.get_entry(entry_id=self._entry_id, request_options=revalidating(self._request_options))
        )
        return self

    async def __aexit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = _directed(self._assigned_fields())
            self._finish(
                await self._service._replace_entry_partial(
                    entry_id=self._entry_id, request_options=self._request_options, **body
                )
                if self._writes(body)
                else self._read
            )


class SchedulesService(_GeneratedSchedulesService):
    """Schedules service with ``update_entry`` and ``edit_entry`` on top of the
    generated surface (``get_entry``, ``replace_entry``, ...)."""

    def update_entry(
        self,
        *,
        entry_id: int,
        summary: str | None = None,
        starts_at: str | None = None,
        ends_at: str | None = None,
        description: str | None = None,
        all_day: bool | None = None,
        participant_ids: list[int] | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        notify: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Set the given fields on a schedule entry: a guarding read, then one PUT.

        Only the arguments you pass are sent. A field left as ``None`` stays
        off the wire, and Basecamp keeps it as it is; ``""``, ``[]`` or
        ``False`` clears it. ``url`` is the join link, read back as
        ``join_url``. ``notify`` is sent only when ``True``: Basecamp acts on
        the key's presence, so a sent ``False`` would do what ``True`` does.

        It reads the entry first, only to refuse a recurring entry or a read
        answering for another entry with :class:`UsageError` before any PUT.
        Nothing from the read is written. Use :meth:`replace_entry` to write
        the whole entry without a read.
        """
        read = self.get_entry(entry_id=entry_id, request_options=revalidating(request_options))
        _refuse_another_entrys_read(entry_id, as_record(read), "update_entry")
        return self._replace_entry_partial(
            entry_id=entry_id,
            summary=summary,
            starts_at=starts_at,
            ends_at=ends_at,
            description=description,
            participant_ids=participant_ids,
            all_day=all_day,
            notify=True if notify else None,
            url=url,
            highlighted=highlighted,
            request_options=request_options,
        )

    def edit_entry(self, *, entry_id: int, request_options: RequestOptions | None = None) -> ScheduleEntryEdit:
        """Read a schedule entry, change it in a ``with`` block, and write what the block assigned.

        Entering the block GETs the entry and exposes its writable fields.
        Exiting cleanly PUTs only the fields the block assigned; a block that
        assigns nothing sends no PUT. If the block raises, nothing is written.
        ``.result`` holds the written entry, or the read when nothing was
        sent::

            with client.schedules.edit_entry(entry_id=123) as e:
                e.summary = f"🚨 {e.summary}"
                e.description = ""  # clears the description
                e.url = e.url  # assigning the current join link still sends it

        Non-recurring entries only: a read carrying a recurrence, or another
        entry's id, raises :class:`UsageError` before the block runs.
        """
        return ScheduleEntryEdit(self, entry_id, request_options)


class AsyncSchedulesService(_GeneratedAsyncSchedulesService):
    """Async schedules service with ``update_entry`` and ``edit_entry``."""

    async def update_entry(
        self,
        *,
        entry_id: int,
        summary: str | None = None,
        starts_at: str | None = None,
        ends_at: str | None = None,
        description: str | None = None,
        all_day: bool | None = None,
        participant_ids: list[int] | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        notify: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Async twin of :meth:`SchedulesService.update_entry`."""
        read = await self.get_entry(entry_id=entry_id, request_options=revalidating(request_options))
        _refuse_another_entrys_read(entry_id, as_record(read), "update_entry")
        return await self._replace_entry_partial(
            entry_id=entry_id,
            summary=summary,
            starts_at=starts_at,
            ends_at=ends_at,
            description=description,
            participant_ids=participant_ids,
            all_day=all_day,
            notify=True if notify else None,
            url=url,
            highlighted=highlighted,
            request_options=request_options,
        )

    def edit_entry(self, *, entry_id: int, request_options: RequestOptions | None = None) -> AsyncScheduleEntryEdit:
        """Async twin of :meth:`SchedulesService.edit_entry`, for ``async with``::

        async with client.schedules.edit_entry(entry_id=123) as e:
            e.summary = f"🚨 {e.summary}"
        updated = e.result
        """
        return AsyncScheduleEntryEdit(self, entry_id, request_options)
