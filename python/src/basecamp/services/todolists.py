"""Todolists service with a one-PUT ``update`` and an ``edit`` that writes what it assigns.

Basecamp keeps every field a to-do list update leaves out (bc3#15113): an
omitted field is unchanged, and ``""`` clears the description. So ``update`` is
one PUT of exactly the fields its caller set, and ``edit`` is a GET and then a
PUT of the fields its ``with`` block assigned. ``replace`` still writes the
whole writable state (``name`` and ``description``), sending ``""`` for an unset
description. ``track_todolist`` is an instruction about the hill chart, not
state: it is sent only when set.

The same URI addresses a to-do list or a group inside one (both read back as
``"type": "Todolist"``), and nothing here tells them apart.

Both write through the generated ``_replace_partial``, so hooks observe the
``replace`` operation (``edit`` adds ``get`` before it).
"""

from __future__ import annotations

from typing import Any

from basecamp.generated.services.todolists import AsyncTodolistsService as _GeneratedAsyncTodolistsService
from basecamp.generated.services.todolists import TodolistsService as _GeneratedTodolistsService
from basecamp.request_options import RequestOptions
from basecamp.services._edit import TrackedEdit, as_record, revalidating


class _TodolistEditBase(TrackedEdit):
    """The edit object a :meth:`TodolistsService.edit` block changes.

    It starts with the list's ``name`` and ``description`` from the read, and
    ``track_todolist`` as ``None``: no response says whether a list is tracked.
    The PUT sends only the fields the block assigns, even when it assigns the
    value already there. Clear the description by assigning ``""``. Set
    ``track_todolist`` to ``True`` to plot the list on the project's hill chart
    or ``False`` to take it off; it is sent beside the stored fields the block
    assigns, or with the read's ``name`` when the block assigns nothing else.
    Assigning ``None`` sends nothing for that field.
    """

    _FIELDS = ("name", "description", "track_todolist")
    _DIRECTIVES = ("track_todolist",)

    name: str
    description: str
    track_todolist: bool | None

    def __init__(self, id: int, request_options: RequestOptions | None) -> None:
        super().__init__()
        self._id = id
        self._request_options = request_options
        self._read: Any = None

    def _load(self, todolist: object) -> None:
        self._read = todolist
        record = as_record(todolist)
        self._seed(
            {
                "name": record.get("name") or "",
                "description": record.get("description") or "",
                "track_todolist": None,
            }
        )

    def _body(self) -> dict[str, Any]:
        body = self._assigned_fields()
        if body.get("track_todolist") is not None and not self._writes(body):
            # The one place an edit sends a field the block did not assign.
            # track_todolist is a directive and never makes an edit PUT on its
            # own, but a block that sets only it still means to change the
            # tracking, and Basecamp refuses a body holding nothing else (400).
            # So the name goes beside it, as the read returned it.
            body["name"] = as_record(self._read).get("name") or ""
        return body


class TodolistEdit(_TodolistEditBase):
    """Context manager returned by :meth:`TodolistsService.edit`.

    Entering the block GETs the list. Exiting cleanly PUTs the fields the
    block assigned, or nothing if it assigned none. If the block raises,
    nothing is written.
    """

    def __init__(self, service: TodolistsService, id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(id, request_options)
        self._service = service

    def __enter__(self) -> TodolistEdit:
        self._load(self._service.get(id=self._id, request_options=revalidating(self._request_options)))
        return self

    def __exit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = self._body()
            self._finish(
                self._service._replace_partial(id=self._id, request_options=self._request_options, **body)
                if self._writes(body)
                else self._read
            )


class AsyncTodolistEdit(_TodolistEditBase):
    """Async twin of :class:`TodolistEdit`, for ``async with``."""

    def __init__(self, service: AsyncTodolistsService, id: int, request_options: RequestOptions | None = None) -> None:
        super().__init__(id, request_options)
        self._service = service

    async def __aenter__(self) -> AsyncTodolistEdit:
        self._load(await self._service.get(id=self._id, request_options=revalidating(self._request_options)))
        return self

    async def __aexit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = self._body()
            self._finish(
                await self._service._replace_partial(id=self._id, request_options=self._request_options, **body)
                if self._writes(body)
                else self._read
            )


class TodolistsService(_GeneratedTodolistsService):
    """Todolists service with ``update`` and ``edit`` on top of the generated
    surface (``get``, ``replace``, ...)."""

    def update(
        self,
        *,
        id: int,
        name: str | None = None,
        description: str | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Set the given fields on a to-do list, in one PUT.

        Only the arguments you pass are sent. A field left as ``None`` stays
        off the wire, and Basecamp keeps it as it is; ``description=""``
        clears the description. ``track_todolist`` plots the list on the
        project's hill chart (``True``) or takes it off (``False``). Use
        :meth:`replace` to write the whole list.
        """
        return self._replace_partial(
            id=id,
            name=name,
            description=description,
            track_todolist=track_todolist,
            request_options=request_options,
        )

    def edit(self, *, id: int, request_options: RequestOptions | None = None) -> TodolistEdit:
        """Read a to-do list, change it in a ``with`` block, and write what the block assigned.

        Entering the block GETs the list and exposes ``name``,
        ``description`` and ``track_todolist``. Exiting cleanly PUTs only the
        fields the block assigned (assigning a field its current value still
        sends it); a block that assigns nothing sends no PUT. If the block
        raises, nothing is written. ``.result`` holds the written list, or the
        read when nothing was sent::

            with client.todolists.edit(id=123) as tl:
                tl.name = f"🚨 {tl.name}"
                tl.description = ""  # clears the description
            updated = tl.result
        """
        return TodolistEdit(self, id, request_options)


class AsyncTodolistsService(_GeneratedAsyncTodolistsService):
    """Async todolists service with ``update`` and ``edit``."""

    async def update(
        self,
        *,
        id: int,
        name: str | None = None,
        description: str | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Async twin of :meth:`TodolistsService.update`."""
        return await self._replace_partial(
            id=id,
            name=name,
            description=description,
            track_todolist=track_todolist,
            request_options=request_options,
        )

    def edit(self, *, id: int, request_options: RequestOptions | None = None) -> AsyncTodolistEdit:
        """Async twin of :meth:`TodolistsService.edit`, for ``async with``::

        async with client.todolists.edit(id=123) as tl:
            tl.name = f"🚨 {tl.name}"
        updated = tl.result
        """
        return AsyncTodolistEdit(self, id, request_options)
