"""Attachments service with ``upload``, bc3's two-request direct upload in one call.

``upload`` makes the generated ``create_direct_upload`` (the blob's filename, byte
size and content type), then the generated ``upload_direct_upload`` for the
``attachable_sgid`` it answered, carrying the bytes. The PUT is addressed by sgid
on the client's own base URL: the create's ``direct_upload.url`` is never
followed, so the Authorization header never leaves the configured origin
(SPEC.md section 18 "Attachment Uploads").

This is hand-written composition over the generated service (AGENTS.md; SPEC.md
section 18 "Hand-Written Composite Methods"). It makes no wire request of its
own, and hooks see the two constituent operations under their own names.
"""

from __future__ import annotations

import base64
import hashlib
import mimetypes
import os
import stat
from collections.abc import AsyncIterable, Callable, Iterable, Iterator
from dataclasses import dataclass
from typing import Any

from basecamp.errors import ApiError, BasecampError, UsageError
from basecamp.executor import RequestBody
from basecamp.generated.services.attachments import AsyncAttachmentsService as _GeneratedAsyncAttachmentsService
from basecamp.generated.services.attachments import AttachmentsService as _GeneratedAttachmentsService
from basecamp.hooks import safe_hook
from basecamp.request_options import RequestOptions

__all__ = [
    "AsyncAttachmentsService",
    "AttachmentsService",
    "UploadedAttachment",
]

#: SPEC section 18 "Attachment Uploads": bc3 sends these refusals without a
#: hint, so the composite supplies one, word for word in every SDK.
STORAGE_LIMIT_HINT = "The account has reached its storage limit. Free up space or upgrade before uploading."
UPLOAD_GONE_HINT = (
    "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. "
    "Start a new upload."
)
UPLOAD_TAKEN_HINT = "This direct upload already holds a file, or you can't upload to it. Start a new upload."

_CREATE_HINTS = {507: STORAGE_LIMIT_HINT}
_PUT_HINTS = {404: UPLOAD_GONE_HINT, 403: UPLOAD_TAKEN_HINT}

_DEFAULT_CONTENT_TYPE = "application/octet-stream"
_CHUNK_SIZE = 64 * 1024

# Python's built-in extension table only, not the host's mime.types files, so
# the default content type is the same on every machine.
_MIME = mimetypes.MimeTypes(filenames=())

ProgressCallback = Callable[[int, "int | None"], None]


def _attribute(value: str) -> str:
    return (
        value.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
        .replace("'", "&#39;")
    )


@dataclass(frozen=True)
class UploadedAttachment:
    """What ``upload`` returns: the attachment to embed, from the create's answer."""

    attachable_sgid: str
    filename: str
    content_type: str
    byte_size: int
    previewable: bool | None = None
    preview_status_url: str | None = None

    def rich_text_tag(self, caption: str | None = None) -> str:
        """``<bc-attachment sgid="…"></bc-attachment>``, with ``caption="…"`` when given.

        Each attribute value is escaped for an HTML attribute (``&`` ``<`` ``>``
        ``"`` ``'``). Content embedding it saves only once the upload's PUT has
        answered: bc3 refuses rich text naming an incomplete upload (422).
        """
        caption_attr = f' caption="{_attribute(caption)}"' if caption is not None else ""
        return f'<bc-attachment sgid="{_attribute(self.attachable_sgid)}"{caption_attr}></bc-attachment>'


class _Progress:
    """The caller's on_progress, remembering the last byte the body reported.

    After the PUT answers, :meth:`finish` reports (size, size) unless the body
    already did, so completion follows what was observed rather than what the
    executor declares: one that streams without declaring progress is not
    reported twice, and one that declares it but reads the body whole is not
    left silent. Every call goes through ``safe_hook``, as RequestBody's do: a
    failing callback must not fail an upload whose requests succeeded.
    """

    __slots__ = ("_callback", "_last")

    def __init__(self, callback: ProgressCallback) -> None:
        self._callback = callback
        self._last: int | None = None

    def __call__(self, sent: int, total: int | None) -> None:
        self._last = sent
        safe_hook(self._callback, sent, total)

    def finish(self, size: int) -> None:
        if self._last != size:
            safe_hook(self._callback, size, size)


@dataclass(frozen=True)
class _Source:
    body: RequestBody
    filename: str
    content_type: str
    byte_size: int
    progress: _Progress | None
    # The source as the hashing pass reads it, without progress; None for a
    # one-shot handle, which is sent without Content-MD5.
    rereadable: RequestBody | None


def _md5() -> Any:
    try:
        return hashlib.md5(usedforsecurity=False)
    except TypeError:  # a hashlib without the keyword
        return hashlib.md5()  # noqa: S324 - a checksum, not security


def content_md5(chunks: Iterable[bytes]) -> str:
    """The Content-MD5 (RFC 1864) of the bytes ``chunks`` yields: the padded base64
    of their 16-byte MD5, fed one chunk at a time so nothing is held whole."""
    digest = _md5()
    for chunk in chunks:
        digest.update(chunk)
    return base64.b64encode(digest.digest()).decode("ascii")


async def acontent_md5(chunks: AsyncIterable[bytes]) -> str:
    """The async twin of :func:`content_md5`."""
    digest = _md5()
    async for chunk in chunks:
        digest.update(chunk)
    return base64.b64encode(digest.digest()).decode("ascii")


def _put_options(options: RequestOptions | None, md5: str | None) -> RequestOptions | None:
    """A copy of the caller's options whose headers carry Content-MD5 in place of
    any header of that name in whatever case; the caller's object is unchanged."""
    if md5 is None:
        return options
    caller = options.headers if options is not None else {}
    headers = {name: value for name, value in caller.items() if name.lower() != "content-md5"}
    headers["Content-MD5"] = md5
    if options is None:
        return RequestOptions(headers=headers)
    return RequestOptions(values=options.values, headers=headers, configure=options.configure)


def _content_type_for(filename: str) -> str:
    ext = os.path.splitext(filename)[1].lower()
    return _MIME.types_map[True].get(ext) or _MIME.types_map[False].get(ext) or _DEFAULT_CONTENT_TYPE


def _checked_size(size: Any) -> int:
    if isinstance(size, bool) or not isinstance(size, int) or size < 0:
        raise UsageError("upload size must be a non-negative integer")
    return size


def _seekable(handle: Any) -> bool:
    return bool(getattr(handle, "seekable", lambda: False)())


def _handle_opener(handle: Any, seekable: bool) -> Callable[[], Iterator[bytes]]:
    """A stream factory over a readable handle: each send starts where the
    handle stood when upload was called, so a resend (SPEC section 7) sends the
    whole file again. A handle that cannot seek can be read once. Whether it
    can seek is asked once, by the caller, so the opener, the retry policy and
    the hash all act on one answer."""
    start = handle.tell() if seekable else None
    opened = [False]

    def open_() -> Iterator[bytes]:
        if start is not None:
            handle.seek(start)
        elif opened[0]:
            raise UsageError("a stream that cannot seek cannot be sent again")
        opened[0] = True
        return iter(lambda: handle.read(_CHUNK_SIZE), b"")

    return open_


def _once_if(body: RequestBody, once: bool) -> RequestBody:
    return body._sent_once() if once else body


def _resolve_source(
    source: Any,
    *,
    filename: str | None,
    content_type: str | None,
    size: int | None,
    on_progress: ProgressCallback | None,
) -> _Source:
    """Everything upload needs to know about the source, checked before any request."""
    if filename is not None and (not isinstance(filename, str) or not filename):
        raise UsageError("upload filename must be a non-empty string")
    if content_type == "":
        content_type = None  # unset, as in every SDK: the extension names the type
    if content_type is not None and not isinstance(content_type, str):
        raise UsageError("upload content_type must be a string")
    if on_progress is not None and not callable(on_progress):
        raise UsageError("upload on_progress must be callable")
    if size is not None:
        size = _checked_size(size)
    progress = _Progress(on_progress) if on_progress is not None else None

    if isinstance(source, bytes | bytearray | memoryview):
        data = bytes(source)
        if size is not None and size != len(data):
            raise UsageError("upload size does not match the bytes given")
        if filename is None:
            raise UsageError("upload of bytes needs a filename")
        byte_size = len(data)
        make: Callable[[str], RequestBody] = lambda ct: RequestBody.from_bytes(  # noqa: E731
            data, content_type=ct, on_progress=progress
        )
        rereadable: RequestBody | None = RequestBody.from_bytes(data)
    elif isinstance(source, str | os.PathLike):
        path = os.fspath(source)
        try:
            info = os.stat(path)
        except OSError as e:
            raise UsageError(f"upload cannot read {path!r}: {e.strerror or e}") from e
        if not stat.S_ISREG(info.st_mode):
            raise UsageError(f"upload source {path!r} is not a regular file")
        byte_size = info.st_size
        if size is not None and size != byte_size:
            raise UsageError("upload size does not match the file's size")
        filename = filename if filename is not None else os.path.basename(path)
        if not filename:
            raise UsageError("upload of a path with no file name needs a filename")
        make = lambda ct: RequestBody.from_file(  # noqa: E731
            path, content_type=ct, length=byte_size, on_progress=progress
        )
        rereadable = RequestBody.from_file(path, length=byte_size)
    elif callable(source) or callable(getattr(source, "read", None)):
        # A stream: its length must be known before the create, which states it.
        if size is None:
            raise UsageError("upload of a stream needs its size")
        byte_size = size
        if filename is None:
            name = getattr(source, "name", None)
            filename = os.path.basename(name) if isinstance(name, str) else None
        if not filename:
            raise UsageError("upload of a stream needs a filename")
        seekable = not callable(source) and _seekable(source)
        opener = source if callable(source) else _handle_opener(source, seekable)
        # A handle that cannot seek is read once: its PUT is sent once and
        # never resent, so the server's answer to it reaches the caller as
        # section 6 maps it (a 503 stays a retryable 503), not as a usage
        # error from a resend that cannot be made.
        once = not callable(source) and not seekable
        make = lambda ct: _once_if(  # noqa: E731
            RequestBody.from_stream(opener, content_type=ct, length=byte_size, on_progress=progress), once
        )
        # A factory and a seekable handle can be read twice: once to hash, then
        # the send (a handle seeks back to where it stood). A one-shot handle
        # is not buffered to hash it.
        rereadable = RequestBody.from_stream(opener) if callable(source) or seekable else None
    else:
        raise UsageError("upload source must be bytes, a file path, a readable handle, or a stream factory")

    resolved_type = content_type or _content_type_for(filename)
    return _Source(
        body=make(resolved_type),
        filename=filename,
        content_type=resolved_type,
        byte_size=byte_size,
        progress=progress,
        rereadable=rereadable,
    )


def _blob(src: _Source) -> dict[str, Any]:
    return {"filename": src.filename, "byte_size": src.byte_size, "content_type": src.content_type}


def _supply_hint(error: BasecampError, hints: dict[int, str]) -> None:
    hint = hints.get(error.http_status) if error.http_status is not None else None
    if hint is not None and not error.hint:
        error.hint = hint


def _sgid(created: Any) -> str:
    sgid = created.get("attachable_sgid") if isinstance(created, dict) else None
    if not isinstance(sgid, str) or not sgid:
        raise ApiError("direct upload answered no attachable_sgid")
    return sgid


def _uploaded(created: dict[str, Any], sgid: str, src: _Source) -> UploadedAttachment:
    def string(key: str, fallback: str) -> str:
        value = created.get(key)
        return value if isinstance(value, str) and value else fallback

    byte_size = created.get("byte_size")
    previewable = created.get("previewable")
    preview_status_url = created.get("preview_status_url")
    return UploadedAttachment(
        attachable_sgid=sgid,
        filename=string("filename", src.filename),
        content_type=string("content_type", src.content_type),
        byte_size=byte_size if isinstance(byte_size, int) and not isinstance(byte_size, bool) else src.byte_size,
        previewable=previewable if isinstance(previewable, bool) else None,
        preview_status_url=preview_status_url if isinstance(preview_status_url, str) and preview_status_url else None,
    )


class AttachmentsService(_GeneratedAttachmentsService):
    """Sync attachments service with the hand-written ``upload`` composite."""

    def upload(
        self,
        source: Any,
        *,
        filename: str | None = None,
        content_type: str | None = None,
        size: int | None = None,
        on_progress: ProgressCallback | None = None,
        request_options: RequestOptions | None = None,
    ) -> UploadedAttachment:
        """Upload a file as an attachment: create a direct upload, then PUT its bytes.

        :param source: ``bytes``; a file path (``str`` or ``os.PathLike``); a readable
            binary handle; or a stream factory (a callable returning an iterable of
            ``bytes``, called afresh for each send). A handle or factory needs ``size``.
        :param filename: Defaults to a path's (or named handle's) base name;
            required for bytes and unnamed streams.
        :param content_type: Defaults to the type the filename's extension names,
            else ``application/octet-stream`` (bc3 sniffs the type itself).
        :param size: The source's exact length in bytes; required for a stream.
        :param on_progress: ``on_progress(sent, total)`` as the bytes go out, and
            ``(size, size)`` once the PUT answers unless the last byte was already
            reported. An exception it raises is swallowed, never failing the upload.
        :param request_options: The create gets them as given; the PUT gets a copy
            whose headers carry Content-MD5 in place of any of the caller's (the
            caller's object is not changed).
        :raises UsageError: Before any request, for a source it cannot size or name.

        The PUT carries Content-MD5 (RFC 1864), hashed before the create, so a
        source that cannot be read fails before anything is staged. bc3 answers a
        repeat PUT 204 only when its Content-MD5 names the file it stored, so the
        header is what makes the PUT's retry (SPEC section 7), or a caller's
        resend, safe. Bytes, a path, a stream factory (called once more to hash)
        and a seekable handle (hashed, then sought back to where it stood) are
        hashed; a handle that cannot seek (a pipe, a socket) is sent without the
        header rather than buffered to hash it, and a resend of it can then be
        refused (403). The hashing pass reports no progress.

        A caller of the generated ``upload_direct_upload`` alone gets no hash: it
        sends Content-MD5 only when the ``request_options`` headers carry it.
        """
        src = _resolve_source(source, filename=filename, content_type=content_type, size=size, on_progress=on_progress)
        # Hashed before the create, so an unreadable source stages nothing.
        md5 = content_md5(src.rereadable.chunks()) if src.rereadable is not None else None
        try:
            created = self.create_direct_upload(blob=_blob(src), request_options=request_options)
        except BasecampError as e:
            _supply_hint(e, _CREATE_HINTS)
            raise
        sgid = _sgid(created)
        try:
            self.upload_direct_upload(
                attachable_sgid=sgid, body=src.body, request_options=_put_options(request_options, md5)
            )
        except BasecampError as e:
            _supply_hint(e, _PUT_HINTS)
            raise
        if src.progress is not None:
            src.progress.finish(src.byte_size)
        return _uploaded(created, sgid, src)


class AsyncAttachmentsService(_GeneratedAsyncAttachmentsService):
    """Async attachments service with the hand-written ``upload`` composite."""

    async def upload(
        self,
        source: Any,
        *,
        filename: str | None = None,
        content_type: str | None = None,
        size: int | None = None,
        on_progress: ProgressCallback | None = None,
        request_options: RequestOptions | None = None,
    ) -> UploadedAttachment:
        """The async twin of :meth:`AttachmentsService.upload`; a stream factory may
        return an async iterable."""
        src = _resolve_source(source, filename=filename, content_type=content_type, size=size, on_progress=on_progress)
        # Hashed before the create, so an unreadable source stages nothing.
        md5 = await acontent_md5(src.rereadable.achunks()) if src.rereadable is not None else None
        try:
            created = await self.create_direct_upload(blob=_blob(src), request_options=request_options)
        except BasecampError as e:
            _supply_hint(e, _CREATE_HINTS)
            raise
        sgid = _sgid(created)
        try:
            await self.upload_direct_upload(
                attachable_sgid=sgid, body=src.body, request_options=_put_options(request_options, md5)
            )
        except BasecampError as e:
            _supply_hint(e, _PUT_HINTS)
            raise
        if src.progress is not None:
            src.progress.finish(src.byte_size)
        return _uploaded(created, sgid, src)
