"""Todos service with a one-PUT ``update`` and an ``edit`` that writes what it assigns.

Basecamp keeps every field a to-do update leaves out (bc3#15113): an omitted
field is unchanged, and ``""`` or ``[]`` clears it. So ``update`` is one PUT of
exactly the fields its caller set, and ``edit`` is a GET and then a PUT of the
fields its ``with`` block assigned. ``replace`` still writes the whole writable
state, sending an explicit clear for each field its caller leaves unset.

Basecamp settles the dates itself: a start date fills an empty due date, and
clearing the due date clears the start date too.

Both write through the generated ``_replace_partial``, so hooks observe the
``replace`` operation (``edit`` adds ``get`` before it).
"""

from __future__ import annotations

from typing import Any

from basecamp.generated.services.todos import AsyncTodosService as _GeneratedAsyncTodosService
from basecamp.generated.services.todos import TodosService as _GeneratedTodosService
from basecamp.generated.types import TodoRepetitionScheduleAttributes
from basecamp.request_options import RequestOptions
from basecamp.services._edit import TrackedEdit, as_record, read_ids, revalidating


def _partial_body(
    *,
    content: str | None = None,
    description: str | None = None,
    assignee_ids: list | None = None,
    completion_subscriber_ids: list | None = None,
    notify: bool | None = None,
    due_on: str | None = None,
    starts_on: str | None = None,
    repetition_schedule_attributes: TodoRepetitionScheduleAttributes | None = None,
) -> dict[str, Any]:
    """The members one PUT sends: what was set, ``notify`` only when true."""
    return {
        "content": content,
        "description": description,
        "assignee_ids": assignee_ids,
        "completion_subscriber_ids": completion_subscriber_ids,
        "notify": True if notify else None,
        "due_on": due_on,
        "starts_on": starts_on,
        "repetition_schedule_attributes": _schedule_attributes(repetition_schedule_attributes),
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


def _seeds(todo: dict[str, Any]) -> dict[str, Any]:
    """The edit object's starting values, from the read. Only an assignment sends one."""
    return {
        "content": todo.get("content") or "",
        "description": todo.get("description") or "",
        "assignee_ids": read_ids(todo, "assignees"),
        "completion_subscriber_ids": read_ids(todo, "completion_subscribers"),
        "due_on": todo.get("due_on") or "",
        "starts_on": todo.get("starts_on") or "",
        # Send directive, not to-do state: never read back.
        "notify": False,
        # Write-only: the read shape (repetition_schedule) is not the write shape.
        "repetition_schedule_attributes": None,
    }


class _TodoEditBase(TrackedEdit):
    """The edit object a :meth:`TodosService.edit` block changes.

    It starts with the to-do's ``content``, ``description``, ``assignee_ids``,
    ``completion_subscriber_ids``, ``due_on`` and ``starts_on`` from the read,
    ``notify`` as ``False`` and ``repetition_schedule_attributes`` as ``None``.
    The PUT sends only the fields the block assigns, even when it assigns the
    value already there; a field it never assigns stays as Basecamp has it.
    Clear a field by assigning ``""`` or ``[]``. Assigning ``None`` sends
    nothing for that field. ``notify`` is sent only when ``True``, and only
    beside a field the block assigned: on its own it sends no PUT.

    Changing a list in place (``t.assignee_ids.append(5)``) is sent, like
    assigning it.
    """

    _DIRECTIVES = ("notify",)
    _FIELDS = (
        "content",
        "description",
        "assignee_ids",
        "completion_subscriber_ids",
        "notify",
        "due_on",
        "starts_on",
        "repetition_schedule_attributes",
    )

    content: str
    description: str
    assignee_ids: list[int]
    completion_subscriber_ids: list[int]
    due_on: str
    starts_on: str
    notify: bool
    repetition_schedule_attributes: TodoRepetitionScheduleAttributes | None

    def __init__(self, todo_id: int, request_options: RequestOptions | None) -> None:
        super().__init__()
        self._todo_id = todo_id
        self._request_options = request_options
        self._read: Any = None

    def _load(self, todo: object) -> None:
        self._read = todo
        self._seed(_seeds(as_record(todo)))

    def _body(self) -> dict[str, Any]:
        return _partial_body(**self._assigned_fields())


class TodoEdit(_TodoEditBase):
    """Context manager returned by :meth:`TodosService.edit`.

    Entering the block GETs the to-do. Exiting cleanly PUTs the fields the
    block assigned, or nothing if it assigned none. If the block raises,
    nothing is written.
    """

    def __init__(self, service: TodosService, todo_id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(todo_id, request_options)
        self._service = service

    def __enter__(self) -> TodoEdit:
        self._load(self._service.get(todo_id=self._todo_id, request_options=revalidating(self._request_options)))
        return self

    def __exit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = self._body()
            self._finish(
                self._service._replace_partial(todo_id=self._todo_id, request_options=self._request_options, **body)
                if self._writes(body)
                else self._read
            )


class AsyncTodoEdit(_TodoEditBase):
    """Async twin of :class:`TodoEdit`, for ``async with``."""

    def __init__(self, service: AsyncTodosService, todo_id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(todo_id, request_options)
        self._service = service

    async def __aenter__(self) -> AsyncTodoEdit:
        self._load(await self._service.get(todo_id=self._todo_id, request_options=revalidating(self._request_options)))
        return self

    async def __aexit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = self._body()
            self._finish(
                await self._service._replace_partial(
                    todo_id=self._todo_id, request_options=self._request_options, **body
                )
                if self._writes(body)
                else self._read
            )


class TodosService(_GeneratedTodosService):
    """Todos service with ``update`` and ``edit`` on top of the generated
    surface (``get``, ``replace``, ...)."""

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
        """Set the given fields on a to-do, in one PUT.

        Only the arguments you pass are sent. A field left as ``None`` stays
        off the wire, and Basecamp keeps it as it is. ``""`` or ``[]`` clears
        a field. ``notify`` is sent only when ``True``.

        A repeating to-do keeps its schedule unless
        ``repetition_schedule_attributes`` is passed; a schedule whose
        ``frequency`` is ``""`` stops it repeating.

        Basecamp settles the dates: a ``starts_on`` on a to-do with no due
        date becomes its ``due_on`` too, and clearing ``due_on`` clears
        ``starts_on``. Use :meth:`replace` to write the whole to-do.
        """
        return self._replace_partial(
            todo_id=todo_id,
            request_options=request_options,
            **_partial_body(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
        )

    def edit(self, *, todo_id: int, request_options: RequestOptions | None = None) -> TodoEdit:
        """Read a to-do, change it in a ``with`` block, and write what the block assigned.

        Entering the block GETs the to-do and exposes its writable fields.
        Exiting cleanly PUTs only the fields the block assigned (assigning a
        field its current value still sends it); a block that assigns
        nothing sends no PUT. If the block raises, nothing is written.
        ``.result`` holds the written to-do, or the read when nothing was
        sent::

            with client.todos.edit(todo_id=123) as t:
                t.content = f"🚨 {t.content}"
                t.due_on = ""  # clears the due date
            updated = t.result

        Changing a list in place (``t.assignee_ids.append(5)``) is sent, like
        assigning it. ``notify`` alone sends no PUT.
        Basecamp settles the dates as for :meth:`update`.
        """
        return TodoEdit(self, todo_id, request_options)


class AsyncTodosService(_GeneratedAsyncTodosService):
    """Async todos service with ``update`` and ``edit``."""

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
        return await self._replace_partial(
            todo_id=todo_id,
            request_options=request_options,
            **_partial_body(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
        )

    def edit(self, *, todo_id: int, request_options: RequestOptions | None = None) -> AsyncTodoEdit:
        """Async twin of :meth:`TodosService.edit`, for ``async with``::

        async with client.todos.edit(todo_id=123) as t:
            t.content = f"🚨 {t.content}"
        updated = t.result
        """
        return AsyncTodoEdit(self, todo_id, request_options)
