"""Tests for attachments.upload, the direct-upload composite (sync + async).

SPEC.md section 18 "Attachment Uploads": CreateDirectUpload, then
UploadDirectUpload PUT by sgid on the client's own origin.
"""

from __future__ import annotations

import asyncio
import io
import json
import os
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Config, UploadedAttachment
from basecamp.errors import (
    ApiError,
    AuthError,
    ForbiddenError,
    LimitExceededError,
    NetworkError,
    NotFoundError,
    RateLimitError,
    UsageError,
)
from basecamp.executor import ExecutorResponse
from basecamp.request_options import RequestOptions
from basecamp.services.attachments import (
    STORAGE_LIMIT_HINT,
    UPLOAD_GONE_HINT,
    UPLOAD_TAKEN_HINT,
    acontent_md5,
    content_md5,
)

BASE = "https://3.basecampapi.com/12345"
SGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864"
CREATE_URL = f"{BASE}/attachments/direct_uploads.json"
# bc3 renders direct_upload.url without .json; the SDK PUTs to the .json path.
DIRECT_UPLOAD_URL = f"{BASE}/attachments/direct_uploads/{SGID}"
PUT_URL = f"{DIRECT_UPLOAD_URL}.json"
DATA = b"hello upload"
DATA_MD5 = "u5DT3gEmPtJ7lZyy7/An+Q=="
VECTORS = Path(__file__).resolve().parents[3] / "conformance" / "vectors" / "content-md5.json"


def created(*, url: str = DIRECT_UPLOAD_URL, **overrides) -> dict:
    # The create's whole answer, as bc3 sends it to a browser too.
    return {
        "id": 1046628513,
        "attachable_sgid": SGID,
        "filename": "logo.png",
        "content_type": "image/png",
        "byte_size": len(DATA),
        "created_at": None,
        "updated_at": None,
        "processed_at": None,
        "image_representation_id": None,
        "metadata": {},
        "signed_id": SGID,
        "url": f"{BASE}/blobs/{SGID}/previews/full",
        "caption": None,
        "previewable": True,
        "preview_status_url": f"{BASE}/attachments/{SGID}.json",
        "direct_upload": {"url": url, "headers": {"Content-type": "image/png"}},
        **overrides,
    }


def account(**config):
    return Client(access_token="test-token", config=Config(**config) if config else None).for_account("12345")


def async_account():
    return AsyncClient(access_token="test-token").for_account("12345")


class TestUpload:
    @respx.mock
    def test_creates_then_puts_the_bytes_by_sgid(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        result = account().attachments.upload(DATA, filename="logo.png")

        assert create.call_count == 1
        assert put.call_count == 1
        assert json.loads(create.calls[0].request.content) == {
            "blob": {"filename": "logo.png", "byte_size": 12, "content_type": "image/png"}
        }
        sent = put.calls[0].request
        assert sent.method == "PUT"
        assert sent.read() == DATA
        assert sent.headers["Content-Type"] == "image/png"
        assert result == UploadedAttachment(
            attachable_sgid=SGID,
            filename="logo.png",
            content_type="image/png",
            byte_size=12,
            previewable=True,
            preview_status_url=f"{BASE}/attachments/{SGID}.json",
        )

    @respx.mock
    def test_never_follows_a_foreign_direct_upload_url(self):
        # respx refuses any request it has no route for, so a PUT to the
        # foreign host fails the test instead of passing quietly.
        respx.post(CREATE_URL).mock(
            return_value=httpx.Response(200, json=created(url=f"https://uploads.example.net/elsewhere/{SGID}"))
        )
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        account().attachments.upload(DATA, filename="logo.png")

        assert put.call_count == 1
        assert put.calls[0].request.headers["Authorization"] == "Bearer test-token"

    @respx.mock
    def test_507_on_create_is_limit_exceeded_with_the_storage_hint_and_no_put(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(507, json={}))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        with pytest.raises(LimitExceededError) as raised:
            account().attachments.upload(DATA, filename="logo.png")

        assert raised.value.code == "limit_exceeded"
        assert raised.value.hint == STORAGE_LIMIT_HINT
        assert not put.called

    @respx.mock
    def test_404_on_put_is_not_found_with_the_deleted_upload_hint(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(404, json={}))

        with pytest.raises(NotFoundError) as raised:
            account().attachments.upload(DATA, filename="logo.png")

        assert raised.value.code == "not_found"
        assert raised.value.hint == UPLOAD_GONE_HINT

    @respx.mock
    def test_403_on_put_is_forbidden_with_the_already_uploaded_hint(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(403))

        with pytest.raises(ForbiddenError) as raised:
            account().attachments.upload(DATA, filename="logo.png")

        assert raised.value.code == "forbidden"
        assert raised.value.hint == UPLOAD_TAKEN_HINT

    @respx.mock
    def test_a_hint_the_server_sent_is_kept(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(403, json={"error_description": "Ask an admin."}))

        with pytest.raises(ForbiddenError) as raised:
            account().attachments.upload(DATA, filename="logo.png")

        assert raised.value.hint == "Ask an admin."

    @respx.mock
    def test_a_stream_without_a_size_is_refused_before_any_request(self):
        create = respx.post(CREATE_URL)

        with pytest.raises(UsageError):
            account().attachments.upload(io.BytesIO(DATA), filename="logo.png")
        with pytest.raises(UsageError):
            account().attachments.upload(lambda: iter([DATA]), filename="logo.png")

        assert not create.called

    @respx.mock
    def test_bytes_without_a_filename_and_a_missing_path_are_refused_before_any_request(self, tmp_path):
        create = respx.post(CREATE_URL)

        with pytest.raises(UsageError):
            account().attachments.upload(DATA)
        with pytest.raises(UsageError):
            account().attachments.upload(tmp_path / "absent.png")
        with pytest.raises(UsageError):
            account().attachments.upload(DATA, filename="logo.png", size=3)

        assert not create.called

    @respx.mock
    def test_a_path_names_the_file_sizes_it_and_types_it_by_extension(self, tmp_path):
        path = tmp_path / "photo.JPG"
        path.write_bytes(DATA)
        create = respx.post(CREATE_URL).mock(
            return_value=httpx.Response(200, json=created(filename="photo.JPG", content_type="image/jpeg"))
        )
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        result = account().attachments.upload(path)

        assert json.loads(create.calls[0].request.content)["blob"] == {
            "filename": "photo.JPG",
            "byte_size": 12,
            "content_type": "image/jpeg",
        }
        assert put.calls[0].request.read() == DATA
        assert put.calls[0].request.headers["Content-Type"] == "image/jpeg"
        assert result.filename == "photo.JPG"

    @respx.mock
    def test_an_unknown_extension_is_octet_stream_and_the_caller_type_wins(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        account().attachments.upload(DATA, filename="notes.zzqq")
        account().attachments.upload(DATA, filename="notes.zzqq", content_type="text/plain")

        types = [json.loads(c.request.content)["blob"]["content_type"] for c in create.calls]
        assert types == ["application/octet-stream", "text/plain"]

    @respx.mock
    def test_an_empty_content_type_is_unset_and_the_extension_names_the_type(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        account().attachments.upload(DATA, filename="logo.png", content_type="")

        assert json.loads(create.calls[0].request.content)["blob"]["content_type"] == "image/png"
        assert put.calls[0].request.headers["Content-Type"] == "image/png"

    @respx.mock
    def test_a_handle_with_a_size_streams_and_reports_progress(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        ticks: list[tuple[int, int | None]] = []

        account().attachments.upload(
            io.BytesIO(DATA), filename="logo.png", size=len(DATA), on_progress=lambda s, t: ticks.append((s, t))
        )

        assert json.loads(create.calls[0].request.content)["blob"]["byte_size"] == 12
        assert put.calls[0].request.read() == DATA
        assert ticks[-1] == (12, 12)

    @respx.mock
    def test_the_default_transport_reports_the_last_byte_once(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        ticks: list[tuple[int, int | None]] = []

        account().attachments.upload(DATA, filename="logo.png", on_progress=lambda s, t: ticks.append((s, t)))

        assert ticks.count((12, 12)) == 1

    @respx.mock
    def test_a_raising_progress_callback_does_not_fail_the_upload(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        def broken(sent, total):
            raise RuntimeError("progress UI broke")

        result = account().attachments.upload(DATA, filename="logo.png", on_progress=broken)

        assert put.call_count == 1
        assert result.attachable_sgid == SGID

    @respx.mock
    def test_a_put_answered_503_is_resent_from_byte_zero(self):
        handle = io.BytesIO(b"xx" + DATA)
        handle.seek(2)
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(side_effect=[httpx.Response(503), httpx.Response(204)])

        account(base_delay=0.001, max_jitter=0.0).attachments.upload(handle, filename="logo.png", size=len(DATA))

        assert put.call_count == 2
        assert [c.request.read() for c in put.calls] == [DATA, DATA]

    @respx.mock
    def test_the_create_answer_wins_and_the_caller_values_fill_its_gaps(self):
        respx.post(CREATE_URL).mock(
            return_value=httpx.Response(200, json={"attachable_sgid": SGID, "filename": "renamed.png"})
        )
        respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        result = account().attachments.upload(DATA, filename="logo.png")

        assert result == UploadedAttachment(
            attachable_sgid=SGID, filename="renamed.png", content_type="image/png", byte_size=12
        )


class TestCreate:
    """attachments.create, the one-request upload, answers the whole attachment."""

    ANSWER = json.loads(
        (Path(__file__).resolve().parents[3] / "spec" / "fixtures" / "attachments" / "create_full.json").read_text()
    )

    @respx.mock
    def test_returns_the_whole_attachment(self):
        respx.post(f"{BASE}/attachments.json").mock(return_value=httpx.Response(201, json=self.ANSWER))

        result = account().attachments.create(content=b"x", content_type="image/png", name="company-logo.png")

        assert result == self.ANSWER
        assert (result["previewable"], result["caption"]) == (True, None)

    @pytest.mark.asyncio
    @respx.mock
    async def test_async_returns_the_whole_attachment(self):
        respx.post(f"{BASE}/attachments.json").mock(return_value=httpx.Response(201, json=self.ANSWER))

        result = await async_account().attachments.create(
            content=b"x", content_type="image/png", name="company-logo.png"
        )

        assert result == self.ANSWER


class TestRichTextTag:
    def test_without_a_caption(self):
        attachment = UploadedAttachment(attachable_sgid="abc--123", filename="f", content_type="t", byte_size=1)
        assert attachment.rich_text_tag() == '<bc-attachment sgid="abc--123"></bc-attachment>'

    def test_with_a_caption_every_attribute_is_escaped(self):
        attachment = UploadedAttachment(attachable_sgid="a&b<c>", filename="f", content_type="t", byte_size=1)
        assert (
            attachment.rich_text_tag(caption='Tom & Jerry\'s "<b>big</b>" day')
            == '<bc-attachment sgid="a&amp;b&lt;c&gt;"'
            ' caption="Tom &amp; Jerry&#39;s &quot;&lt;b&gt;big&lt;/b&gt;&quot; day"></bc-attachment>'
        )

    def test_an_empty_caption_is_still_a_caption(self):
        attachment = UploadedAttachment(attachable_sgid="s", filename="f", content_type="t", byte_size=1)
        assert attachment.rich_text_tag(caption="") == '<bc-attachment sgid="s" caption=""></bc-attachment>'


def _vector_cases() -> list[tuple[str, bytes, str]]:
    cases = json.loads(VECTORS.read_text(encoding="utf-8"))["cases"]
    out = []
    for case in cases:
        if "repeat" in case:
            data = case["repeat"]["byte"].encode("ascii") * case["repeat"]["count"]
        else:
            data = case["utf8"].encode("utf-8")
        out.append((case["name"], data, case["contentMD5"]))
    return out


def _uneven(data: bytes) -> list[bytes]:
    return [data[:7], data[7:71], data[71:]]


class TestContentMD5:
    def test_the_shared_vectors_whole_byte_by_byte_and_uneven(self):
        cases = _vector_cases()
        assert len(cases) >= 20
        for name, data, expected in cases:
            assert content_md5([data]) == expected, name
            if len(data) <= 65536:
                assert content_md5(data[i : i + 1] for i in range(len(data))) == expected, name
            assert content_md5(_uneven(data)) == expected, name

    def test_the_async_digest_agrees(self):
        async def chunks(parts: list[bytes]):
            for part in parts:
                yield part

        for name, data, expected in _vector_cases():
            assert asyncio.run(acontent_md5(chunks(_uneven(data)))) == expected, name

    def test_the_hints_word_for_word(self):
        assert UPLOAD_GONE_HINT == (
            "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. "
            "Start a new upload."
        )
        assert UPLOAD_TAKEN_HINT == (
            "This direct upload already holds a file, or you can't upload to it. Start a new upload."
        )
        assert STORAGE_LIMIT_HINT == (
            "The account has reached its storage limit. Free up space or upgrade before uploading."
        )


def _md5_header(request: httpx.Request) -> list[str]:
    return [value for name, value in request.headers.multi_items() if name.lower() == "content-md5"]


class TestUploadContentMD5:
    @respx.mock
    def test_the_put_carries_the_bytes_md5_and_the_create_none(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        account().attachments.upload(DATA, filename="logo.png")

        assert _md5_header(put.calls[0].request) == [DATA_MD5]
        assert _md5_header(create.calls[0].request) == []

    @respx.mock
    def test_each_rereadable_source_is_hashed(self, tmp_path):
        path = tmp_path / "logo.png"
        path.write_bytes(DATA)
        opens = []

        def factory():
            opens.append(1)
            return iter([DATA[:5], DATA[5:]])

        at_five = io.BytesIO(b"xxxxx" + DATA)
        at_five.seek(5)
        sources = {
            "str path": lambda: account().attachments.upload(str(path)),
            "PathLike": lambda: account().attachments.upload(path),
            "seekable handle": lambda: account().attachments.upload(io.BytesIO(DATA), filename="a.png", size=12),
            "handle from its position": lambda: account().attachments.upload(at_five, filename="a.png", size=12),
            "stream factory": lambda: account().attachments.upload(factory, filename="a.png", size=12),
        }
        for kind, call in sources.items():
            respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
            put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))
            call()
            assert put.calls.last.request.read() == DATA, kind
            assert _md5_header(put.calls.last.request) == [DATA_MD5], kind
        # Once to hash, once to send.
        assert len(opens) == 2

    @respx.mock
    def test_a_file_larger_than_one_chunk_is_hashed_as_the_vector_says(self, tmp_path):
        name, data, expected = next(c for c in _vector_cases() if c[0] == '1000003 x "a"')
        path = tmp_path / "big.bin"
        path.write_bytes(data)
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created(byte_size=len(data))))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        account().attachments.upload(path)

        assert len(data) > 64 * 1024, name
        assert _md5_header(put.calls[0].request) == [expected]

    @respx.mock
    def test_a_one_shot_handle_is_sent_without_content_md5(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        read_fd, write_fd = os.pipe()
        os.write(write_fd, DATA)
        os.close(write_fd)
        with os.fdopen(read_fd, "rb", buffering=0) as pipe:
            account().attachments.upload(pipe, filename="logo.png", size=12)

        assert put.calls[0].request.read() == DATA
        assert _md5_header(put.calls[0].request) == []

    @respx.mock
    def test_hashing_reports_no_progress(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        ticks: list[tuple[int, int | None]] = []

        account().attachments.upload(
            lambda: iter([DATA]), filename="logo.png", size=12, on_progress=lambda s, t: ticks.append((s, t))
        )

        assert ticks == [(12, 12)]

    @respx.mock
    def test_an_unreadable_source_fails_before_the_create(self):
        create = respx.post(CREATE_URL)

        def broken():
            raise OSError("gone")

        with pytest.raises(OSError):
            account().attachments.upload(broken, filename="logo.png", size=12)
        assert not create.called

    @respx.mock
    def test_a_503_then_204_resends_the_same_content_md5(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(side_effect=[httpx.Response(503), httpx.Response(204)])

        account(base_delay=0.001, max_jitter=0.0).attachments.upload(DATA, filename="logo.png")

        assert put.call_count == 2
        assert [_md5_header(call.request) for call in put.calls] == [[DATA_MD5], [DATA_MD5]]

    @respx.mock
    def test_a_callers_content_md5_is_replaced_on_the_put_and_their_options_untouched(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        values = {"probe": 1}
        options = RequestOptions(values=values, headers={"content-MD5": "wrong", "X-Trace": "t1"})
        before = dict(options.headers)

        account().attachments.upload(DATA, filename="logo.png", request_options=options)

        sent = put.calls[0].request
        assert _md5_header(sent) == [DATA_MD5]
        assert sent.headers["X-Trace"] == "t1"
        # The create gets the caller's options as given.
        assert _md5_header(create.calls[0].request) == ["wrong"]
        assert dict(options.headers) == before
        assert options.values is values

    def test_an_empty_filename_or_bad_size_is_refused_before_any_request(self):
        with respx.mock(assert_all_called=False) as mock:
            create = mock.post(CREATE_URL)
            with pytest.raises(UsageError):
                account().attachments.upload(DATA, filename="")
            for size in (-1, 1.5, "12", True):
                with pytest.raises(UsageError):
                    account().attachments.upload(lambda: iter([DATA]), filename="logo.png", size=size)
            assert not create.called


class TestAsyncUploadContentMD5:
    @respx.mock
    @pytest.mark.asyncio
    async def test_an_async_factory_is_hashed_and_a_503_resends_the_same_md5(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(side_effect=[httpx.Response(503), httpx.Response(204)])
        opens = []

        def factory():
            opens.append(1)

            async def gen():
                yield DATA[:3]
                yield DATA[3:]

            return gen()

        client = AsyncClient(access_token="test-token", config=Config(base_delay=0.001, max_jitter=0.0))
        await client.for_account("12345").attachments.upload(factory, filename="logo.png", size=12)

        assert put.call_count == 2
        assert [_md5_header(call.request) for call in put.calls] == [[DATA_MD5], [DATA_MD5]]
        assert len(opens) == 3

    @respx.mock
    @pytest.mark.asyncio
    async def test_bytes_and_a_callers_header(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        options = RequestOptions(headers={"CONTENT-md5": "wrong"})

        await async_account().attachments.upload(DATA, filename="logo.png", request_options=options)

        assert _md5_header(put.calls[0].request) == [DATA_MD5]
        assert _md5_header(create.calls[0].request) == ["wrong"]
        assert dict(options.headers) == {"CONTENT-md5": "wrong"}


class TestAsyncUpload:
    @respx.mock
    @pytest.mark.asyncio
    async def test_creates_then_puts_the_bytes_by_sgid(self):
        respx.post(CREATE_URL).mock(
            return_value=httpx.Response(200, json=created(url=f"https://uploads.example.net/elsewhere/{SGID}"))
        )
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        result = await async_account().attachments.upload(DATA, filename="logo.png")

        assert put.call_count == 1
        assert put.calls[0].request.method == "PUT"
        assert result.attachable_sgid == SGID

    @respx.mock
    @pytest.mark.asyncio
    async def test_hints_on_create_and_put(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(507, json={}))
        with pytest.raises(LimitExceededError) as raised:
            await async_account().attachments.upload(DATA, filename="logo.png")
        assert raised.value.hint == STORAGE_LIMIT_HINT

        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        respx.put(PUT_URL).mock(return_value=httpx.Response(404, json={}))
        with pytest.raises(NotFoundError) as raised_put:
            await async_account().attachments.upload(DATA, filename="logo.png")
        assert raised_put.value.hint == UPLOAD_GONE_HINT

    @respx.mock
    @pytest.mark.asyncio
    async def test_progress_reports_the_last_byte_once_and_a_raising_callback_is_contained(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))
        ticks: list[tuple[int, int | None]] = []

        await async_account().attachments.upload(
            DATA, filename="logo.png", on_progress=lambda s, t: ticks.append((s, t))
        )
        assert ticks.count((12, 12)) == 1

        def broken(sent, total):
            raise RuntimeError("progress UI broke")

        result = await async_account().attachments.upload(DATA, filename="logo.png", on_progress=broken)
        assert put.call_count == 2
        assert result.attachable_sgid == SGID

    @respx.mock
    @pytest.mark.asyncio
    async def test_an_empty_content_type_is_unset_and_the_extension_names_the_type(self):
        create = respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(204))

        await async_account().attachments.upload(DATA, filename="logo.png", content_type="")

        assert json.loads(create.calls[0].request.content)["blob"]["content_type"] == "image/png"
        assert put.calls[0].request.headers["Content-Type"] == "image/png"

    @respx.mock
    @pytest.mark.asyncio
    async def test_a_stream_without_a_size_is_refused_before_any_request(self):
        create = respx.post(CREATE_URL)
        with pytest.raises(UsageError):
            await async_account().attachments.upload(lambda: iter([DATA]), filename="logo.png")
        assert not create.called


def _pipe(data: bytes = DATA):
    """A handle that cannot seek: read once, so a resend of it is impossible."""
    read_fd, write_fd = os.pipe()
    os.write(write_fd, data)
    os.close(write_fd)
    return os.fdopen(read_fd, "rb", buffering=0)


class _Refreshing:
    refreshable = True

    def __init__(self):
        self.refreshes = 0

    def access_token(self) -> str:
        return "new-token" if self.refreshes else "old-token"

    def refresh(self) -> bool:
        self.refreshes += 1
        return True


class TestOneShotStream:
    """A handle that cannot seek is sent once (SPEC section 18): the server's
    answer to that one send reaches the caller as section 6 maps it, never a
    usage error from a resend that cannot be made."""

    @respx.mock
    def test_a_503_keeps_its_status_retryable_flag_and_retry_after(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(503, headers={"Retry-After": "7"}))

        with _pipe() as pipe, pytest.raises(ApiError) as caught:
            account(base_delay=0.001, max_jitter=0.0).attachments.upload(pipe, filename="logo.png", size=12)

        assert not isinstance(caught.value, UsageError)
        assert caught.value.http_status == 503
        assert caught.value.retryable is True
        assert caught.value.retry_after == 7
        assert put.call_count == 1

    @respx.mock
    def test_a_429_is_rate_limited_with_its_retry_after(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(429, headers={"Retry-After": "3"}))

        with _pipe() as pipe, pytest.raises(RateLimitError) as caught:
            account(base_delay=0.001, max_jitter=0.0).attachments.upload(pipe, filename="logo.png", size=12)

        assert caught.value.retry_after == 3
        assert caught.value.retryable is True
        assert put.call_count == 1

    @respx.mock
    def test_a_network_failure_is_network_and_retryable(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(side_effect=httpx.ConnectError("reset"))

        with _pipe() as pipe, pytest.raises(NetworkError) as caught:
            account(base_delay=0.001, max_jitter=0.0).attachments.upload(pipe, filename="logo.png", size=12)

        assert caught.value.retryable is True
        assert put.call_count == 1

    @respx.mock
    def test_a_401_is_auth_and_spends_no_refresh_on_a_replay_it_cannot_make(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(401))
        provider = _Refreshing()
        client = Client(token_provider=provider, config=Config(base_delay=0.001, max_jitter=0.0))

        with _pipe() as pipe, pytest.raises(AuthError):
            client.for_account("12345").attachments.upload(pipe, filename="logo.png", size=12)

        assert put.call_count == 1
        assert provider.refreshes == 0

    @respx.mock
    def test_a_seekable_handle_still_retries(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(side_effect=[httpx.Response(503), httpx.Response(204)])

        account(base_delay=0.001, max_jitter=0.0).attachments.upload(io.BytesIO(DATA), filename="logo.png", size=12)

        assert put.call_count == 2
        assert [call.request.content for call in put.calls] == [DATA, DATA]

    @respx.mock
    @pytest.mark.asyncio
    async def test_async_a_503_keeps_its_status_and_is_sent_once(self):
        respx.post(CREATE_URL).mock(return_value=httpx.Response(200, json=created()))
        put = respx.put(PUT_URL).mock(return_value=httpx.Response(503, headers={"Retry-After": "7"}))
        client = AsyncClient(access_token="test-token", config=Config(base_delay=0.001, max_jitter=0.0))

        with _pipe() as pipe, pytest.raises(ApiError) as caught:
            await client.for_account("12345").attachments.upload(pipe, filename="logo.png", size=12)

        assert caught.value.http_status == 503
        assert caught.value.retryable is True
        assert caught.value.retry_after == 7
        assert put.call_count == 1

    def test_an_app_executor_is_told_the_put_may_be_sent_once(self):
        seen = []

        class Executor:
            def execute(self, request):
                seen.append(request)
                if request.operation_id == "CreateDirectUpload":
                    return ExecutorResponse(
                        status=200, headers={"Content-Type": "application/json"}, body=json.dumps(created()).encode()
                    )
                return ExecutorResponse(status=204, headers={}, body=b"")

        with _pipe() as pipe:
            Client(executor=Executor()).for_account("12345").attachments.upload(pipe, filename="logo.png", size=12)

        put = next(r for r in seen if r.operation_id == "UploadDirectUpload")
        assert put.retry_policy.max_attempts == 1
