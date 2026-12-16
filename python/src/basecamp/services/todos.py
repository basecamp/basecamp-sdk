"""Todos service with merge-safe ``update`` and read-modify-write ``edit``.

Both compose the public ``get`` and ``replace`` methods, so hooks observe
the two wire operations (``get`` then ``replace``), not a synthetic
composite.

Neither is atomic: there is no conditional-update signal on this endpoint,
so a concurrent write between the GET and PUT is overwritten — last write
wins for the whole representation. The window is one round-trip. Use
``replace`` to overwrite deliberately.
"""

from __future__ import annotations

from typing import Any

from basecamp.errors import UsageError
from basecamp.generated.services.todos import AsyncTodosService as _GeneratedAsyncTodosService
from basecamp.generated.services.todos import TodosService as _GeneratedTodosService
from basecamp.generated.types import TodoRepetitionScheduleAttributes
from basecamp.request_options import RequestOptions
from basecamp.services._merge_safe import require_mapping, revalidating, writable_id_list, writable_string

_ESCAPE = "replace()"


def _fields_from_todo(todo: dict[str, Any]) -> dict[str, Any]:
    """Derive a todo's full writable state from a GET response.

    Every value here is resent in the full-replace PUT, so every value is
    validated before it is read. The plain ``or ""`` this replaced coerced each
    falsey non-string (``False``, ``0``, ``[]``, ``{}``) to ``""`` — erasing the
    field on a call that never mentioned it — and passed ``42``/``True``
    straight through to be written verbatim. Python has no typed decoder
    between the GET and this read (``get`` returns ``dict[str, Any]``), so the
    check is explicit work here rather than something the layer below already
    did. See :mod:`basecamp.services._merge_safe` and #576.
    """
    body = require_mapping(todo, record="Todo", operation="GetTodo", escape=_ESCAPE)
    due_on = writable_string(body, "due_on", record="Todo", escape=_ESCAPE)
    # Validated even when it is then dropped, so a malformed value still refuses the write.
    starts_on = writable_string(body, "starts_on", record="Todo", escape=_ESCAPE)
    return {
        "content": writable_string(body, "content", record="Todo", escape=_ESCAPE),
        "description": writable_string(body, "description", record="Todo", escape=_ESCAPE),
        "assignee_ids": writable_id_list(body, "assignees", record="Todo", escape=_ESCAPE),
        "completion_subscriber_ids": writable_id_list(body, "completion_subscribers", record="Todo", escape=_ESCAPE),
        "due_on": due_on,
        # A start date with no due date is a legacy row Basecamp heals on its
        # next save by dropping the start date (bc3 ``Todo``), so it reads as no
        # start date: a write that leaves it untouched sends neither date.
        "starts_on": starts_on if due_on else "",
        # Send directive, not todo state: never populated from the current
        # todo; sent only when True.
        "notify": False,
        # Write-only directive, like notify: the read shape
        # (repetition_schedule) is not the write shape, so it is never
        # populated from the current todo and sent only when set. Omitted,
        # Basecamp keeps the current schedule.
        "repetition_schedule_attributes": None,
    }


def _settle_dates(fields: dict[str, Any], current_due_on: str) -> dict[str, Any]:
    """Make the dates the PUT sends the dates Basecamp will store.

    A to-do with a start date always has a due date: Basecamp's
    ``Todo#starts_on=`` fills a blank due date with the start date, and a
    blank due date clears the start date. So a start date left without a due
    date means one of two things. When the to-do had a due date, the write
    cleared it, and the start date goes with it. When it had none, the write
    set a start date, and the due date becomes that day too. Nothing else is
    adjusted (SPEC.md §5 "Dates").
    """
    if not fields["due_on"] and fields["starts_on"]:
        if current_due_on:
            fields["starts_on"] = ""
        else:
            fields["due_on"] = fields["starts_on"]
    return fields


def _replace_kwargs(fields: dict[str, Any]) -> dict[str, Any]:
    """Serialize full writable state for the replace transport.

    Content, description, both ID lists and both dates are always sent,
    empties included: ``""`` and ``[]`` are how a clear is expressed, never
    omission (a presence-aware server keeps what a body omits) and never
    null (SPEC.md §18); notify is sent only when True; the repetition
    schedule is sent only when set, without its None members (a ``""``
    frequency included).
    """
    for key in ("assignee_ids", "completion_subscriber_ids"):
        if fields[key] is None:
            raise UsageError(f"{key} must be a list of person IDs; use [] to clear — a full write has no None state")
    return {
        "content": fields["content"],
        "description": fields["description"],
        "assignee_ids": list(fields["assignee_ids"]),
        "completion_subscriber_ids": list(fields["completion_subscriber_ids"]),
        "due_on": fields["due_on"] or "",
        "starts_on": fields["starts_on"] or "",
        "notify": True if fields["notify"] else None,
        "repetition_schedule_attributes": _schedule_attributes(fields["repetition_schedule_attributes"]),
    }


def _schedule_attributes(value: TodoRepetitionScheduleAttributes | None) -> dict[str, Any] | None:
    # A plain dict for the generated transport's ``dict`` parameter. A copy,
    # not a rewrite: a ``""`` frequency (stop repeating) goes out as is. A
    # None member is left out, here and in the schedule, since a composite
    # never puts null on the wire (SPEC.md §18).
    if value is None:
        return None
    attrs: dict[str, Any] = {k: v for k, v in value.items() if v is not None}
    schedule = attrs.get("schedule")
    if isinstance(schedule, dict):
        attrs["schedule"] = {k: v for k, v in schedule.items() if v is not None}
    return attrs


class _TodoEditBase:
    """Shared writable state for :class:`TodoEdit` / :class:`AsyncTodoEdit`.

    Inside the ``with`` block the edit object exposes the todo's full
    writable state: ``content``, ``description``, ``assignee_ids``,
    ``completion_subscriber_ids``, ``due_on``, ``starts_on``, and
    ``notify``. Clearing a field means setting it empty (``""`` for
    strings and dates, ``[]`` for ID lists) — an untouched field keeps its
    current value.

    ``repetition_schedule_attributes`` is write-only, like ``notify``: never
    populated from the current todo (it starts as ``None``), and sent only
    when set, so leaving it unset keeps a repeating to-do's schedule. A
    schedule whose ``frequency`` is ``""`` stops the to-do repeating.
    """

    content: str
    description: str
    assignee_ids: list[int]
    completion_subscriber_ids: list[int]
    due_on: str
    starts_on: str
    notify: bool
    repetition_schedule_attributes: TodoRepetitionScheduleAttributes | None

    def __init__(self, todo_id: int) -> None:
        self._todo_id = todo_id
        self._current_due_on = ""
        self._result: dict[str, Any] | None = None
        self._completed = False

    def _load(self, todo: dict[str, Any]) -> None:
        for key, value in _fields_from_todo(todo).items():
            setattr(self, key, value)
        self._current_due_on = self.due_on

    def _fields(self) -> dict[str, Any]:
        return _settle_dates(self._raw_fields(), self._current_due_on)

    def _raw_fields(self) -> dict[str, Any]:
        return {
            "content": self.content,
            "description": self.description,
            "assignee_ids": self.assignee_ids,
            "completion_subscriber_ids": self.completion_subscriber_ids,
            "due_on": self.due_on,
            "starts_on": self.starts_on,
            "notify": self.notify,
            "repetition_schedule_attributes": self.repetition_schedule_attributes,
        }

    @property
    def result(self) -> dict[str, Any]:
        """The updated todo, available after the ``with`` block exits cleanly."""
        if not self._completed or self._result is None:
            raise RuntimeError("edit has not completed")
        return self._result


class TodoEdit(_TodoEditBase):
    """Read-modify-write context manager returned by :meth:`TodosService.edit`.

    Entering the block GETs the current todo; exiting cleanly PUTs the
    whole representation back. If the block raises, the edit aborts and
    nothing is written.
    """

    def __init__(self, service: TodosService, todo_id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(todo_id)
        self._service = service
        self._request_options = request_options

    def __enter__(self) -> TodoEdit:
        self._load(self._service.get(todo_id=self._todo_id, request_options=revalidating(self._request_options)))
        return self

    def __exit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            self._result = self._service.replace(
                todo_id=self._todo_id, request_options=self._request_options, **_replace_kwargs(self._fields())
            )
            self._completed = True


class AsyncTodoEdit(_TodoEditBase):
    """Async twin of :class:`TodoEdit`, for ``async with``."""

    def __init__(self, service: AsyncTodosService, todo_id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(todo_id)
        self._service = service
        self._request_options = request_options

    async def __aenter__(self) -> AsyncTodoEdit:
        self._load(await self._service.get(todo_id=self._todo_id, request_options=revalidating(self._request_options)))
        return self

    async def __aexit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            self._result = await self._service.replace(
                todo_id=self._todo_id, request_options=self._request_options, **_replace_kwargs(self._fields())
            )
            self._completed = True


def _overlay(fields: dict[str, Any], **updates: Any) -> dict[str, Any]:
    for key, value in updates.items():
        if value is not None:
            fields[key] = value
    return fields


class TodosService(_GeneratedTodosService):
    """Todos service with merge-safe ``update`` and ``edit`` on top of the
    generated surface (``get``, ``replace``, ...)."""

    def update(
        self,
        *,
        todo_id: int,
        content: str | None = None,
        description: str | None = None,
        assignee_ids: list | None = None,
        completion_subscriber_ids: list | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: TodoRepetitionScheduleAttributes | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Set the given fields on a todo and preserve everything else.

        GETs the current todo, overlays the explicitly-passed keyword
        arguments, and PUTs the full representation back. An omitted
        (``None``) field is untouched, guaranteed; an explicitly-passed
        empty list clears. A repeating to-do keeps its schedule unless
        ``repetition_schedule_attributes`` is passed: the schedule is never
        sent back, and Basecamp keeps one a PUT doesn't mention. Passed, it is
        sent verbatim and decides the schedule; a schedule whose
        ``frequency`` is ``""`` stops the to-do repeating.

        Dates follow what Basecamp stores (SPEC.md §5): clearing ``due_on``
        clears ``starts_on`` too, and a ``starts_on`` on a to-do with no due
        date becomes its ``due_on`` as well. Clearing both dates stops a
        repeating to-do.

        Not atomic: a concurrent write between the GET and PUT is
        overwritten (last write wins for the whole representation; the
        window is one round-trip). Use :meth:`replace` to overwrite
        deliberately, or :meth:`edit` to clear fields.
        """
        current = _fields_from_todo(self.get(todo_id=todo_id, request_options=revalidating(request_options)))
        current_due_on = current["due_on"]
        fields = _overlay(
            current,
            content=content,
            description=description,
            assignee_ids=assignee_ids,
            completion_subscriber_ids=completion_subscriber_ids,
            notify=notify,
            due_on=due_on,
            starts_on=starts_on,
            repetition_schedule_attributes=repetition_schedule_attributes,
        )
        return self.replace(
            todo_id=todo_id,
            request_options=request_options,
            **_replace_kwargs(_settle_dates(fields, current_due_on)),
        )

    def edit(self, *, todo_id: int, request_options: RequestOptions | None = None) -> TodoEdit:
        """Open a read-modify-write edit of a todo, as a context manager.

        Entering the ``with`` block GETs the current todo and exposes its
        full writable state; exiting cleanly PUTs the whole representation
        back. Clearing a field means setting it empty (``""`` / ``[]``).
        If the block raises, nothing is written. The updated todo is
        available as ``.result`` after the block::

            with client.todos.edit(todo_id=123) as t:
                t.content = f"🚨 {t.content}"
                t.due_on = ""  # clearing = setting empty on a full object
            updated = t.result

        Dates follow what Basecamp stores (SPEC.md §5): clearing ``due_on``
        clears ``starts_on`` too, and a ``starts_on`` on a to-do with no due
        date becomes its ``due_on`` as well. A repeating to-do keeps its
        schedule unless the block sets ``repetition_schedule_attributes``; a
        schedule whose ``frequency`` is ``""`` stops it repeating.

        Not atomic: a concurrent write between the GET and PUT is
        overwritten (last write wins for the whole representation; the
        window is one round-trip).
        """
        return TodoEdit(self, todo_id, request_options)


class AsyncTodosService(_GeneratedAsyncTodosService):
    """Async todos service with merge-safe ``update`` and ``edit``."""

    async def update(
        self,
        *,
        todo_id: int,
        content: str | None = None,
        description: str | None = None,
        assignee_ids: list | None = None,
        completion_subscriber_ids: list | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: TodoRepetitionScheduleAttributes | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Async twin of :meth:`TodosService.update`."""
        current = _fields_from_todo(await self.get(todo_id=todo_id, request_options=revalidating(request_options)))
        current_due_on = current["due_on"]
        fields = _overlay(
            current,
            content=content,
            description=description,
            assignee_ids=assignee_ids,
            completion_subscriber_ids=completion_subscriber_ids,
            notify=notify,
            due_on=due_on,
            starts_on=starts_on,
            repetition_schedule_attributes=repetition_schedule_attributes,
        )
        return await self.replace(
            todo_id=todo_id,
            request_options=request_options,
            **_replace_kwargs(_settle_dates(fields, current_due_on)),
        )

    def edit(self, *, todo_id: int, request_options: RequestOptions | None = None) -> AsyncTodoEdit:
        """Async twin of :meth:`TodosService.edit`, for ``async with``::

        async with client.todos.edit(todo_id=123) as t:
            t.content = f"🚨 {t.content}"
        updated = t.result
        """
        return AsyncTodoEdit(self, todo_id, request_options)
