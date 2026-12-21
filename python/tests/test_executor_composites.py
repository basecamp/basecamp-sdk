"""Every hand-written composite hands its request options to each generated call it makes."""

from __future__ import annotations

import base64
import json
import re

import pytest

from basecamp import AsyncClient, Client, Config, ExecutorResponse, RequestOptions

FAST = Config(base_url="https://3.basecampapi.com", max_retries=1, base_delay=0.001, max_jitter=0.0)

TODO = {"id": 1, "content": "c", "description": "", "assignees": [], "completion_subscribers": [], "due_on": None}
TODOLIST = {"id": 2, "name": "n", "description": ""}
DOCUMENT = {"id": 3, "title": "t", "content": ""}
ENTRY = {"id": 4, "summary": "s", "starts_at": "2026-01-01", "ends_at": "2026-01-01", "all_day": True}
PERSON_SGID = (
    base64.urlsafe_b64encode(json.dumps({"_rails": {"data": "gid://bc3/Person/8", "pur": "attachable"}}).encode())
    .decode()
    .rstrip("=")
    + "--0123456789abcdef"
)
PERSON = {"id": 8, "name": "P", "attachable_sgid": PERSON_SGID}
BUCKET = {"id": 7, "name": "B", "type": "Project"}
LINE = {"id": 42, "type": "Chat::Lines::Text", "content": "hi", "bucket": BUCKET}

ROUTES = [
    ("GET", r"/todos/1\.json", TODO),
    ("PUT", r"/todos/1\.json", TODO),
    ("GET", r"/todolists/2\.json", TODOLIST),
    ("PUT", r"/todolists/2\.json", TODOLIST),
    ("GET", r"/documents/3\.json", DOCUMENT),
    ("PUT", r"/documents/3\.json", DOCUMENT),
    ("GET", r"/schedule_entries/4\.json", ENTRY),
    ("PUT", r"/schedule_entries/4\.json", ENTRY),
    ("PUT", r"/card_tables/cards/5\.json", {"id": 5}),
    ("GET", r"/people/8\.json", PERSON),
    ("POST", r"/recordings/9/comments\.json", {"id": 10}),
    ("GET", r"/uploads/11\.json", {"id": 11, "download_url": "https://3.basecampapi.com/999/blobs/x/download/f.txt"}),
    ("GET", r"/blobs/x/download/f\.txt", None),
    ("GET", r"/projects/7\.json", {"id": 7, "dock": [{"id": 50, "name": "chat"}]}),
    ("GET", r"/chats/50/lines/42\.json", "404"),
    ("GET", r"/chats\.json", [{"id": 60, "bucket": BUCKET}]),
    ("GET", r"/chats/60/lines/42\.json", LINE),
    ("POST", r"/attachments/direct_uploads\.json", {"attachable_sgid": "sgid--1", "filename": "a.txt"}),
    ("PUT", r"/attachments/direct_uploads/sgid--1\.json", "204"),
]


def answer(request):
    path = request.url.split("?")[0]
    for method, pattern, body in ROUTES:
        if request.method == method and re.search(pattern.replace(r"\.json", r"(\.json)?") + "$", path):
            if body == "404":
                return ExecutorResponse(status=404)
            if body == "204":
                return ExecutorResponse(status=204)
            if body is None:
                return ExecutorResponse(status=200, headers={"Content-Type": "text/plain"}, body=b"file")
            return ExecutorResponse(
                status=200, headers={"Content-Type": "application/json"}, body=json.dumps(body).encode()
            )
    return ExecutorResponse(status=599)


class Recorder:
    def __init__(self):
        self.requests = []

    def execute(self, request):
        self.requests.append(request)
        return answer(request)


class AsyncRecorder(Recorder):
    async def execute(self, request):  # type: ignore[override]
        self.requests.append(request)
        return answer(request)


# freshness="omit": every mode but the default must reach each request too, and
# omit changes nothing a stub answers (require would fail the stub's reads).
OPTIONS = RequestOptions(
    headers={"Cache-Control": "max-age=600", "X-Composite": "yes"}, values={"tag": "c"}, freshness="omit"
)

#: The composites that read before they write (SPEC section 18 rule 7): the read
#: revalidates. The edits, and update_entry, which reads only to refuse a
#: recurring entry. The other updates are one write and make no read.
READ_FIRST = {"todos.edit", "todolists.edit", "documents.edit", "schedules.edit_entry", "schedules.update_entry"}


def carries_the_callers_options(request, *, revalidated=False):
    """The caller's values and headers reach the request; an edit's read is sent with Cache-Control: no-cache."""
    assert request.request_options.values is OPTIONS.values or request.request_options is OPTIONS, request.url
    assert request.headers["X-Composite"] == "yes", request.url
    assert request.request_options.freshness == "omit", (request.operation_id, request.url)
    expected = "no-cache" if revalidated else "max-age=600"
    assert request.headers["Cache-Control"] == expected, (request.operation_id, request.url)
    return True


def run(executor, call):
    call(Client(executor=executor, config=FAST).for_account("999"))
    return executor.requests


def _edit(cm, attr, value):
    with cm as edit:
        setattr(edit, attr, value)


CALLS = {
    "todos.update": (lambda a: a.todos.update(todo_id=1, content="x", request_options=OPTIONS), 1),
    "todos.edit": (lambda a: _edit(a.todos.edit(todo_id=1, request_options=OPTIONS), "content", "x"), 2),
    "todolists.update": (lambda a: a.todolists.update(id=2, name="x", request_options=OPTIONS), 1),
    "todolists.edit": (lambda a: _edit(a.todolists.edit(id=2, request_options=OPTIONS), "name", "x"), 2),
    "documents.update": (lambda a: a.documents.update(document_id=3, title="x", request_options=OPTIONS), 1),
    "documents.edit": (lambda a: _edit(a.documents.edit(document_id=3, request_options=OPTIONS), "title", "x"), 2),
    "schedules.update_entry": (
        lambda a: a.schedules.update_entry(entry_id=4, summary="x", request_options=OPTIONS),
        2,
    ),
    "schedules.edit_entry": (
        lambda a: _edit(a.schedules.edit_entry(entry_id=4, request_options=OPTIONS), "summary", "x"),
        2,
    ),
    "cards.update": (lambda a: a.cards.update(card_id=5, title="x", request_options=OPTIONS), 1),
    "comments.expand_mentions": (
        lambda a: a.comments.expand_mentions(content="hi", person_ids=[8], request_options=OPTIONS),
        1,
    ),
    "comments.create_with_mentions": (
        lambda a: a.comments.create_with_mentions(recording_id=9, content="hi", mentions=[8], request_options=OPTIONS),
        2,
    ),
    "recordings.summarize (typed read)": (
        lambda a: a.recordings.summarize(bucket_id=7, recording_id=1, recording_type="Todo", request_options=OPTIONS),
        1,
    ),
    "recordings.summarize (chat line, dock and listing)": (
        lambda a: a.recordings.summarize(
            bucket_id=7, recording_id=42, recording_type="Chat::Lines::Text", request_options=OPTIONS
        ),
        4,
    ),
    "attachments.upload": (
        lambda a: a.attachments.upload(b"hi", filename="a.txt", request_options=OPTIONS),
        2,
    ),
}


@pytest.mark.parametrize("name", sorted(CALLS))
def test_every_constituent_request_carries_the_callers_options(name):
    call, expected = CALLS[name]
    requests = run(Recorder(), call)
    assert len(requests) >= expected, [r.url for r in requests]
    read_first = name in READ_FIRST
    for index, request in enumerate(requests):
        carries_the_callers_options(request, revalidated=read_first and index == 0)
    if read_first:
        assert [r.method for r in requests] == ["GET", "PUT"]
        assert requests[0].headers["Cache-Control"] == "no-cache"
        assert requests[1].request_options is OPTIONS
    elif name.endswith(("update", "update_entry")):
        assert [r.method for r in requests] == ["PUT"]
        assert requests[0].request_options is OPTIONS


def test_the_chat_line_search_reaches_the_dock_and_the_listing():
    requests = run(Recorder(), CALLS["recordings.summarize (chat line, dock and listing)"][0])
    ops = [r.operation_id for r in requests]
    assert "GetProject" in ops
    assert "ListCampfires" in ops
    assert requests[-1].url.split("?")[0].endswith("/chats/60/lines/42.json")


def test_upload_download_passes_options_to_the_metadata_read_only():
    requests = run(Recorder(), lambda a: a.uploads.download(upload_id=11, request_options=OPTIONS))
    assert [r.operation_id for r in requests] == ["GetUpload", "DownloadURL"]
    assert requests[0].request_options is OPTIONS
    assert "X-Composite" not in requests[1].headers


def test_attachment_upload_creates_then_puts_by_sgid_and_reports_completion():
    ticks = []
    requests = run(
        Recorder(),
        lambda a: a.attachments.upload(b"hi", filename="a.txt", on_progress=lambda s, t: ticks.append((s, t))),
    )
    assert [(r.operation_id, r.method) for r in requests] == [
        ("CreateDirectUpload", "POST"),
        ("UploadDirectUpload", "PUT"),
    ]
    # The stub matches either spelling, so the path is pinned here.
    assert requests[1].url.split("?")[0].endswith("/attachments/direct_uploads/sgid--1.json")
    assert requests[1].body.read() == b"hi"
    # This executor reads no body, so the composite reports the finished
    # upload once, itself.
    assert ticks == [(2, 2)]


class StreamingRecorder(Recorder):
    """Sends a body chunk by chunk, reporting progress, without declaring it."""

    def execute(self, request):
        if request.body is not None and not isinstance(request.body, bytes | bytearray):
            b"".join(request.body.chunks())
        return super().execute(request)


class ReadingRecorder(Recorder):
    """Declares upload progress but reads the body whole, reporting none."""

    supports_upload_progress = True

    def execute(self, request):
        if request.body is not None and not isinstance(request.body, bytes | bytearray):
            request.body.read()
        return super().execute(request)


class AsyncStreamingRecorder(AsyncRecorder):
    async def execute(self, request):  # type: ignore[override]
        if request.body is not None and not isinstance(request.body, bytes | bytearray):
            async for _ in request.body.achunks():
                pass
        return await super().execute(request)


class AsyncReadingRecorder(AsyncRecorder):
    supports_upload_progress = True

    async def execute(self, request):  # type: ignore[override]
        if request.body is not None and not isinstance(request.body, bytes | bytearray):
            request.body.read()
        return await super().execute(request)


class DirectProgressRecorder(Recorder):
    """Calls the body's on_progress itself, as an app executor may."""

    supports_upload_progress = True

    def execute(self, request):
        if getattr(request.body, "on_progress", None) is not None:
            request.body.on_progress(1, request.body.length)
        return super().execute(request)


class AsyncDirectProgressRecorder(AsyncRecorder):
    supports_upload_progress = True

    async def execute(self, request):  # type: ignore[override]
        if getattr(request.body, "on_progress", None) is not None:
            request.body.on_progress(1, request.body.length)
        return await super().execute(request)


def test_attachment_upload_survives_a_raising_callback_an_executor_calls_directly():
    ex = DirectProgressRecorder()
    run(ex, lambda a: a.attachments.upload(b"hi", filename="a.txt", on_progress=_raise))
    assert [r.operation_id for r in ex.requests] == ["CreateDirectUpload", "UploadDirectUpload"]


@pytest.mark.asyncio
async def test_async_attachment_upload_survives_a_raising_callback_an_executor_calls_directly():
    ex = AsyncDirectProgressRecorder()
    account = AsyncClient(executor=ex, config=FAST).for_account("999")
    result = await account.attachments.upload(b"hi", filename="a.txt", on_progress=_raise)
    assert result.byte_size == 2
    assert [r.operation_id for r in ex.requests] == ["CreateDirectUpload", "UploadDirectUpload"]


def _raise(sent, total):
    raise RuntimeError("progress UI broke")


@pytest.mark.parametrize("executor", [StreamingRecorder, ReadingRecorder, Recorder])
def test_attachment_upload_reports_its_last_byte_exactly_once(executor):
    # Completion follows what the body reported, not the executor's flag: one
    # that streams without declaring it is not reported twice, and one that
    # declares it but reads the body whole is not left silent.
    ticks = []
    run(
        executor(),
        lambda a: a.attachments.upload(b"hi", filename="a.txt", on_progress=lambda s, t: ticks.append((s, t))),
    )
    assert ticks.count((2, 2)) == 1
    assert ticks[-1] == (2, 2)


@pytest.mark.parametrize("executor", [StreamingRecorder, ReadingRecorder, Recorder])
def test_attachment_upload_survives_a_raising_progress_callback(executor):
    result = run(executor(), lambda a: a.attachments.upload(b"hi", filename="a.txt", on_progress=_raise))
    assert [r.operation_id for r in result] == ["CreateDirectUpload", "UploadDirectUpload"]


@pytest.mark.asyncio
@pytest.mark.parametrize("executor", [AsyncStreamingRecorder, AsyncReadingRecorder, AsyncRecorder])
async def test_async_attachment_upload_reports_its_last_byte_exactly_once(executor):
    ticks = []
    account = AsyncClient(executor=executor(), config=FAST).for_account("999")
    await account.attachments.upload(b"hi", filename="a.txt", on_progress=lambda s, t: ticks.append((s, t)))
    assert ticks.count((2, 2)) == 1
    assert ticks[-1] == (2, 2)


@pytest.mark.asyncio
@pytest.mark.parametrize("executor", [AsyncStreamingRecorder, AsyncReadingRecorder, AsyncRecorder])
async def test_async_attachment_upload_survives_a_raising_progress_callback(executor):
    ex = executor()
    account = AsyncClient(executor=ex, config=FAST).for_account("999")
    result = await account.attachments.upload(b"hi", filename="a.txt", on_progress=_raise)
    assert result.byte_size == 2
    assert [r.operation_id for r in ex.requests] == ["CreateDirectUpload", "UploadDirectUpload"]


def test_without_options_a_composite_sends_none():
    requests = run(Recorder(), lambda a: a.todos.update(todo_id=1, content="x"))
    assert all("X-Composite" not in r.headers for r in requests)


@pytest.mark.asyncio
async def test_async_composites_carry_the_callers_options():
    ex = AsyncRecorder()
    account = AsyncClient(executor=ex, config=FAST).for_account("999")
    await account.todos.update(todo_id=1, content="x", request_options=OPTIONS)
    async with account.documents.edit(document_id=3, request_options=OPTIONS) as d:
        d.title = "x"
    await account.schedules.update_entry(entry_id=4, summary="x", request_options=OPTIONS)
    async with account.todolists.edit(id=2, request_options=OPTIONS) as tl:
        tl.name = "x"
    await account.cards.update(card_id=5, title="x", request_options=OPTIONS)
    await account.comments.create_with_mentions(recording_id=9, content="hi", mentions=[8], request_options=OPTIONS)
    await account.recordings.summarize(
        bucket_id=7, recording_id=42, recording_type="Chat::Lines::Text", request_options=OPTIONS
    )
    await account.uploads.download(upload_id=11, request_options=OPTIONS)
    governed = [r for r in ex.requests if r.operation_id != "DownloadURL"]
    assert len(governed) >= 14
    # The two edits and update_entry each read first; the other update reads nothing.
    assert [r.method for r in governed[:7]] == ["PUT", "GET", "PUT", "GET", "PUT", "GET", "PUT"]
    edit_reads = {1, 3, 5}
    assert all(carries_the_callers_options(r, revalidated=i in edit_reads) for i, r in enumerate(governed))


class CachingExecutor:
    """An app executor with its own response cache: a GET is served from it
    unless the request says Cache-Control: no-cache."""

    def __init__(self, cache, origin):
        self.cache = cache
        self.origin = origin
        self.reached_origin = []

    def execute(self, request):
        revalidate = "no-cache" in request.headers.get("Cache-Control", "")
        if request.method == "GET" and not revalidate and request.url in self.cache:
            return self.cache[request.url]
        self.reached_origin.append(request)
        response = self.origin(request)
        if request.method == "GET":
            self.cache[request.url] = response
        return response


def _todo_response(**fields):
    return ExecutorResponse(
        status=200, headers={"Content-Type": "application/json"}, body=json.dumps({**TODO, **fields}).encode()
    )


def test_an_edit_read_bypasses_an_app_cache_and_update_reads_nothing():
    url = "https://3.basecampapi.com/999/todos/1.json"
    stale = _todo_response(description="stale description")

    def origin(request):
        if request.method == "PUT":
            return _todo_response(**json.loads(request.body.read()))
        return _todo_response(description="fresh description")

    ex = CachingExecutor({url: stale}, origin)
    account = Client(executor=ex, config=FAST).for_account("999")
    # The control: a plain read with the same options IS served from the cache.
    cached = account.todos.get(todo_id=1, request_options=OPTIONS)
    assert cached["description"] == "stale description"
    assert ex.reached_origin == []

    with account.todos.edit(todo_id=1, request_options=OPTIONS) as todo:
        assert todo.description == "fresh description"
        todo.content = "new"
    assert [r.method for r in ex.reached_origin] == ["GET", "PUT"]
    assert json.loads(ex.reached_origin[1].body.read()) == {"content": "new"}

    account.todos.update(todo_id=1, content="newer", request_options=OPTIONS)
    assert [r.method for r in ex.reached_origin] == ["GET", "PUT", "PUT"]
    assert json.loads(ex.reached_origin[2].body.read()) == {"content": "newer"}


def test_a_read_only_composite_keeps_the_callers_cache_policy():
    requests = run(Recorder(), CALLS["recordings.summarize (typed read)"][0])
    assert requests[0].headers["Cache-Control"] == "max-age=600"


# --- identities ---------------------------------------------------------------
#
# One client serving identities an app executor routes on a per-call value or,
# with none, on its own `current`: state the SDK never sees, as an app's
# "current account" would be. Each identity's project dock lists only its own
# Campfire, and only that Campfire holds the line for it.

DOCKS = {"a": 77, "b": 88, "default": 99}


def _identity_answer(request, executor):
    values = request.request_options.values if request.request_options else {}
    who = values.get("identity", executor.current)
    path = request.url.split("?")[0].split("/999", 1)[1]
    executor.seen.append((who, path))
    campfire = re.fullmatch(r"/chats/(\d+)/lines/42(\.json)?", path)
    if re.fullmatch(r"/projects/7(\.json)?", path):
        body = {"id": 7, "dock": [{"id": DOCKS[who], "name": "chat", "enabled": True}]}
    elif campfire and int(campfire.group(1)) == DOCKS[who]:
        body = LINE
    else:
        return ExecutorResponse(status=404)
    return ExecutorResponse(status=200, headers={"Content-Type": "application/json"}, body=json.dumps(body).encode())


class IdentityExecutor:
    def __init__(self):
        self.seen = []
        self.current = "default"

    def execute(self, request):
        return _identity_answer(request, self)


class AsyncIdentityExecutor(IdentityExecutor):
    async def execute(self, request):  # type: ignore[override]
        return _identity_answer(request, self)


# (the executor's own current identity, the call's request options)
IDENTITY_CALLS = [
    ("default", RequestOptions(values={"identity": "a"})),
    ("default", RequestOptions(values={"identity": "b"})),
    # No request options at all: the executor alone knows who is calling.
    ("a", None),
    ("b", None),
    ("default", None),
    ("default", RequestOptions(headers={"X-Request-Tag": "t"})),
]


def _assert_identities_kept_apart(results, seen):
    assert [r["campfire_id"] for r in results] == [77, 88, 77, 88, 99, 99]
    paths = lambda who: [p.removesuffix(".json") for w, p in seen if w == who]  # noqa: E731
    # B, whether named by a value or by the executor's own state, reads its own
    # dock and never tries a Campfire A's dock listed.
    assert paths("b") == ["/projects/7", "/chats/88/lines/42"] * 2
    # Under an app executor even plain calls (a non-cache header included)
    # read their own dock.
    assert paths("default") == ["/projects/7", "/chats/99/lines/42"] * 2


def test_two_identities_through_one_client_never_share_the_campfire_index():
    ex = IdentityExecutor()
    account = Client(executor=ex, config=FAST).for_account("999")
    results = []
    for current, options in IDENTITY_CALLS:
        ex.current = current
        results.append(
            account.recordings.summarize(
                bucket_id=7, recording_id=42, recording_type="Chat::Lines::Text", request_options=options
            )
        )
    _assert_identities_kept_apart(results, ex.seen)


@pytest.mark.asyncio
async def test_async_two_identities_through_one_client_never_share_the_campfire_index():
    ex = AsyncIdentityExecutor()
    account = AsyncClient(executor=ex, config=FAST).for_account("999")
    results = []
    for current, options in IDENTITY_CALLS:
        ex.current = current
        results.append(
            await account.recordings.summarize(
                bucket_id=7, recording_id=42, recording_type="Chat::Lines::Text", request_options=options
            )
        )
    _assert_identities_kept_apart(results, ex.seen)


# -- SPEC section 13: an executor's own error passes through every composite ----


class AppError(Exception):
    """The app's own error type: no composite branch may take it for an SDK error."""


class FailsAt(Recorder):
    """Answers as Recorder does, but raises one AppError on request number `at`."""

    def __init__(self, at):
        super().__init__()
        self.at = at
        self.error = AppError(f"offline at request {at}")

    def execute(self, request):
        self.requests.append(request)
        if len(self.requests) == self.at:
            raise self.error
        return answer(request)


class AsyncFailsAt(FailsAt):
    async def execute(self, request):  # type: ignore[override]
        return FailsAt.execute(self, request)


#: Every composite, the upload download included. The chat-line summarize
#: walks the 404-means-elsewhere branches (dock read, line reads, listing),
#: each an `except NotFoundError` a foreign error must not be taken for.
FAULT_CALLS = {
    **{name: call for name, (call, _) in CALLS.items()},
    "uploads.download (metadata read)": lambda a: a.uploads.download(upload_id=11, request_options=OPTIONS),
}


def _request_count(call):
    return len(run(Recorder(), call))


@pytest.mark.parametrize("name", sorted(FAULT_CALLS))
def test_an_executor_error_at_any_request_reaches_the_caller_as_itself(name):
    call = FAULT_CALLS[name]
    # The download's hop 1 keeps the fixed network error (SPEC sections 9, 14).
    total = _request_count(call) - (1 if name.startswith("uploads.download") else 0)
    assert total >= 1
    for at in range(1, total + 1):
        ex = FailsAt(at)
        with pytest.raises(AppError) as info:
            run(ex, call)
        assert info.value is ex.error, (name, at)
        assert info.value.__cause__ is None, (name, at)
        assert len(ex.requests) == at, (name, at, [r.url for r in ex.requests])


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "call",
    [
        lambda a: a.todos.update(todo_id=1, content="x"),
        lambda a: a.cards.update(card_id=5, title="x"),
        lambda a: a.schedules.update_entry(entry_id=4, summary="x"),
        lambda a: a.comments.create_with_mentions(recording_id=9, content="hi", mentions=[8]),
        lambda a: a.recordings.summarize(bucket_id=7, recording_id=42, recording_type="Chat::Lines::Text"),
        lambda a: a.uploads.download(upload_id=11),
    ],
)
async def test_async_composites_pass_an_executor_error_through(call):
    count = AsyncRecorder()
    await call(AsyncClient(executor=count, config=FAST).for_account("999"))
    total = len([r for r in count.requests if r.operation_id != "DownloadURL"])
    for at in range(1, total + 1):
        ex = AsyncFailsAt(at)
        with pytest.raises(AppError) as info:
            await call(AsyncClient(executor=ex, config=FAST).for_account("999"))
        assert info.value is ex.error
        assert len(ex.requests) == at
