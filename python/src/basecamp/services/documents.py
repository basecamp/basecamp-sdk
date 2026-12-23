"""Documents service with a one-PUT ``update`` and an ``edit`` that writes what it assigns.

Basecamp keeps every field a document update leaves out (bc3#15113): an
omitted field is unchanged, and ``""`` clears it. So ``update`` is one PUT of
exactly the fields its caller set, and ``edit`` is a GET and then a PUT of the
fields its ``with`` block assigned. ``replace`` still writes the whole writable
state (``title`` and ``content``), sending ``""`` for an unset one. A cleared
title reads back as ``"Untitled"``.

Both write through the generated ``_replace_partial``, so hooks observe the
``replace`` operation (``edit`` adds ``get`` before it).
"""

from __future__ import annotations

from typing import Any

from basecamp.generated.services.documents import (
    AsyncDocumentsService as _GeneratedAsyncDocumentsService,
)
from basecamp.generated.services.documents import DocumentsService as _GeneratedDocumentsService
from basecamp.request_options import RequestOptions
from basecamp.services._edit import TrackedEdit, as_record, revalidating


class _DocumentEditBase(TrackedEdit):
    """The edit object a :meth:`DocumentsService.edit` block changes.

    It starts with the document's ``title`` and ``content`` from the read. The
    PUT sends only the fields the block assigns, even when it assigns the value
    already there. Clear a field by assigning ``""``. Assigning ``None`` sends
    nothing for that field.
    """

    _FIELDS = ("title", "content")

    title: str
    content: str

    def __init__(self, document_id: int, request_options: RequestOptions | None) -> None:
        super().__init__()
        self._document_id = document_id
        self._request_options = request_options
        self._read: Any = None
        self._content_version: str | None = None

    def _load(self, document: object) -> None:
        self._read = document
        record = as_record(document)
        self._content_version = record.get("content_version")
        self._seed({"title": record.get("title") or "", "content": record.get("content") or ""})


class DocumentEdit(_DocumentEditBase):
    """Context manager returned by :meth:`DocumentsService.edit`.

    Entering the block GETs the document. Exiting cleanly PUTs the fields the
    block assigned, or nothing if it assigned none. If the block raises,
    nothing is written.
    """

    def __init__(
        self, service: DocumentsService, document_id: int, request_options: RequestOptions | None = None
    ) -> None:
        super().__init__(document_id, request_options)
        self._service = service

    def __enter__(self) -> DocumentEdit:
        self._load(
            self._service.get(document_id=self._document_id, request_options=revalidating(self._request_options))
        )
        return self

    def __exit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = self._assigned_fields()
            self._finish(
                self._service._replace_partial(
                    document_id=self._document_id,
                    content_version=self._content_version,
                    request_options=self._request_options,
                    **body,
                )
                if self._writes(body)
                else self._read
            )


class AsyncDocumentEdit(_DocumentEditBase):
    """Async twin of :class:`DocumentEdit`, for ``async with``."""

    def __init__(
        self, service: AsyncDocumentsService, document_id: int, request_options: RequestOptions | None = None
    ) -> None:
        super().__init__(document_id, request_options)
        self._service = service

    async def __aenter__(self) -> AsyncDocumentEdit:
        self._load(
            await self._service.get(document_id=self._document_id, request_options=revalidating(self._request_options))
        )
        return self

    async def __aexit__(self, exc_type: object, exc: object, tb: object) -> None:
        if exc_type is None:
            body = self._assigned_fields()
            self._finish(
                await self._service._replace_partial(
                    document_id=self._document_id,
                    content_version=self._content_version,
                    request_options=self._request_options,
                    **body,
                )
                if self._writes(body)
                else self._read
            )


class DocumentsService(_GeneratedDocumentsService):
    """Documents service with ``update`` and ``edit`` on top of the generated
    surface (``get``, ``replace``, ...)."""

    def update(
        self,
        *,
        document_id: int,
        title: str | None = None,
        content: str | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Set the given fields on a document, in one PUT.

        Only the arguments you pass are sent. A field left as ``None`` stays
        off the wire, and Basecamp keeps it as it is; ``""`` clears it. Use
        :meth:`replace` to write the whole document.

        It reads nothing, so without ``content_version`` it overwrites an edit
        someone saved after your read. Pass the ``content_version`` of that read
        and the update raises :class:`~basecamp.ContentVersionConflictError`
        instead, saving nothing. Never pass one fetched just to send: a fresh
        version always matches.
        """
        return self._replace_partial(
            document_id=document_id,
            title=title,
            content=content,
            content_version=content_version,
            request_options=request_options,
        )

    def edit(self, *, document_id: int, request_options: RequestOptions | None = None) -> DocumentEdit:
        """Read a document, change it in a ``with`` block, and write what the block assigned.

        Entering the block GETs the document and exposes ``title`` and
        ``content``. Exiting cleanly PUTs only the fields the block assigned
        (assigning a field its current value still sends it); a block that
        assigns nothing sends no PUT. If the block raises, nothing is written.

        The PUT carries the ``content_version`` the GET read. If anyone edits the
        title or content between the two, exiting the block raises
        :class:`~basecamp.ContentVersionConflictError` and saves nothing,
        whichever field the block assigned. Run the ``with`` block again to redo
        the change on the document as it is now; it never reruns by itself.

        ``.result`` holds the written document, or the read when nothing was
        sent::

            with client.documents.edit(document_id=123) as d:
                d.title = f"🚨 {d.title}"
                d.content = ""  # clears the body
            updated = d.result
        """
        return DocumentEdit(self, document_id, request_options)


class AsyncDocumentsService(_GeneratedAsyncDocumentsService):
    """Async documents service with ``update`` and ``edit``."""

    async def update(
        self,
        *,
        document_id: int,
        title: str | None = None,
        content: str | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Async twin of :meth:`DocumentsService.update`."""
        return await self._replace_partial(
            document_id=document_id,
            title=title,
            content=content,
            content_version=content_version,
            request_options=request_options,
        )

    def edit(self, *, document_id: int, request_options: RequestOptions | None = None) -> AsyncDocumentEdit:
        """Async twin of :meth:`DocumentsService.edit`, for ``async with``::

        async with client.documents.edit(document_id=123) as d:
            d.title = f"🚨 {d.title}"
        updated = d.result
        """
        return AsyncDocumentEdit(self, document_id, request_options)
