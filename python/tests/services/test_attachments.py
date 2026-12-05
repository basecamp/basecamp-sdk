"""Tests for attachments.upload, the direct-upload composite (sync + async).

SPEC.md section 18 "Attachment Uploads": CreateDirectUpload, then
UploadDirectUpload PUT by sgid on the client's own origin.
"""

from __future__ import annotations

import io
import json

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client, Config, UploadedAttachment
from basecamp.errors import ForbiddenError, LimitExceededError, NotFoundError, UsageError
from basecamp.services.attachments import STORAGE_LIMIT_HINT, UPLOAD_GONE_HINT, UPLOAD_TAKEN_HINT

BASE = "https://3.basecampapi.com/12345"
SGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864"
CREATE_URL = f"{BASE}/attachments/direct_uploads.json"
PUT_URL = f"{BASE}/attachments/direct_uploads/{SGID}"
DATA = b"hello upload"


def created(*, url: str = PUT_URL, **overrides) -> dict:
    return {
        "id": 1046628513,
        "attachable_sgid": SGID,
        "filename": "logo.png",
        "content_type": "image/png",
        "byte_size": len(DATA),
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
