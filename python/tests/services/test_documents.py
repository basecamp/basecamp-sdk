"""Tests for the documents update / edit / replace surface (sync + async).

Basecamp keeps every field a document update leaves out (bc3#15113), so
``update`` is one PUT of the fields its caller set and ``edit`` PUTs the fields
its block assigned. ``replace`` still writes both ``title`` and ``content``,
sending ``""`` for an unset one.
"""

from __future__ import annotations

import json
from pathlib import Path

import httpx
import pytest
import respx

from basecamp import AsyncClient, Client
from basecamp.hooks import BasecampHooks, OperationInfo

BASE = "https://3.basecampapi.com/12345"

_FIXTURES = Path(__file__).resolve().parents[3] / "spec" / "fixtures"


def load_fixture(rel: str) -> dict:
    return json.loads((_FIXTURES / rel).read_text(encoding="utf-8"))


def _document(document_id: int = 5001, **overrides) -> dict:
    # Source the full validated fixture for shape (every required Document field
    # is present), then keep the test-critical override values that the
    # assertions verify flow through to the PUT body.
    return {
        **load_fixture("documents/get.json"),
        "id": document_id,
        "title": "Project Overview",
        "content": "<div>The plan so far.</div>",
        **overrides,
    }


def _put_body(route) -> dict:
    return json.loads(route.calls[-1].request.content)


class _RecordingHooks(BasecampHooks):
    def __init__(self) -> None:
        self.operations: list[str] = []

    def on_operation_start(self, info: OperationInfo) -> None:
        self.operations.append(f"{info.service}.{info.operation}")


def _sync_documents(hooks: BasecampHooks | None = None):
    return Client(access_token="test-token", hooks=hooks).for_account("12345").documents


def _async_documents(hooks: BasecampHooks | None = None):
    return AsyncClient(access_token="test-token", hooks=hooks).for_account("12345").documents


def _routes(document: dict | None = None):
    body = _document() if document is None else document
    get_route = respx.get(f"{BASE}/documents/5001.json").mock(return_value=httpx.Response(200, json=body))
    put_route = respx.put(f"{BASE}/documents/5001.json").mock(
        return_value=httpx.Response(200, json=_document(title="written"))
    )
    return get_route, put_route


class TestSyncUpdate:
    @respx.mock
    def test_one_put_of_the_set_fields_and_no_get(self):
        get_route, put_route = _routes()

        result = _sync_documents().update(document_id=5001, title="Q3 Plan")

        assert not get_route.called
        assert put_route.call_count == 1
        assert _put_body(put_route) == {"title": "Q3 Plan"}
        assert result["title"] == "written"

    @respx.mock
    def test_explicit_empty_string_is_sent_and_clears(self):
        _, put_route = _routes()

        _sync_documents().update(document_id=5001, content="")

        assert _put_body(put_route) == {"content": ""}

    @respx.mock
    def test_a_call_that_sets_nothing_is_sent_as_it_is(self):
        get_route, put_route = _routes()

        _sync_documents().update(document_id=5001)

        assert not get_route.called
        assert _put_body(put_route) == {}

    @respx.mock
    def test_hooks_observe_replace_alone(self):
        _routes()

        hooks = _RecordingHooks()
        _sync_documents(hooks).update(document_id=5001, title="observed")

        assert hooks.operations == ["documents.replace"]


class TestSyncEdit:
    @respx.mock
    def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        with _sync_documents().edit(document_id=5001) as d:
            assert d.title == "Project Overview"
            assert d.content == "<div>The plan so far.</div>"
            d.content = ""

        assert _put_body(put_route) == {"content": ""}
        assert d.result["title"] == "written"

    @respx.mock
    def test_assigning_the_value_already_there_still_sends_it(self):
        _, put_route = _routes()

        with _sync_documents().edit(document_id=5001) as d:
            d.title = d.title

        assert _put_body(put_route) == {"title": "Project Overview"}

    @respx.mock
    def test_a_block_that_assigns_nothing_sends_no_put_and_returns_the_read(self):
        _, put_route = _routes()

        with _sync_documents().edit(document_id=5001) as d:
            pass

        assert not put_route.called
        assert d.result["title"] == "Project Overview"

    @respx.mock
    def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"), _sync_documents().edit(document_id=5001) as d:
            d.title = "never written"
            raise RuntimeError("abort")

        assert not put_route.called

    @respx.mock
    def test_result_raises_before_completion(self):
        _routes()

        edit = _sync_documents().edit(document_id=5001)
        with pytest.raises(RuntimeError, match="edit has not completed"):
            _ = edit.result

    @respx.mock
    def test_hooks_observe_get_then_replace(self):
        _routes()

        hooks = _RecordingHooks()
        with _sync_documents(hooks).edit(document_id=5001) as d:
            d.title = "observed"

        assert hooks.operations == ["documents.get", "documents.replace"]


class TestSyncReplace:
    @respx.mock
    def test_sparse_replace_issues_no_get_and_sends_unset_cleared(self):
        get_route, put_route = _routes()

        result = _sync_documents().replace(document_id=5001, title="the whole new document")

        assert result["id"] == 5001
        assert not get_route.called, "replace is the deliberate overwrite — it reads nothing first"
        # The unset field goes out as its clear, never left to omission.
        assert _put_body(put_route) == {"title": "the whole new document", "content": ""}

    @respx.mock
    def test_replace_content_alone_sends_the_title_cleared(self):
        _, put_route = _routes()

        _sync_documents().replace(document_id=5001, content="<p>body</p>")

        assert _put_body(put_route) == {"title": "", "content": "<p>body</p>"}

    @respx.mock
    def test_replace_naming_no_member_sends_an_empty_body(self):
        # No fill when the caller set nothing: an empty body is a 400 today and
        # stays one, rather than becoming a 200 that clears both fields.
        _, put_route = _routes()

        _sync_documents().replace(document_id=5001)

        assert _put_body(put_route) == {}


class TestAsyncUpdate:
    @respx.mock
    @pytest.mark.asyncio
    async def test_one_put_of_the_set_fields_and_no_get(self):
        get_route, put_route = _routes()

        result = await _async_documents().update(document_id=5001, content="<p>new</p>")

        assert not get_route.called
        assert _put_body(put_route) == {"content": "<p>new</p>"}
        assert result["title"] == "written"


class TestAsyncEdit:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sends_only_the_assigned_fields(self):
        _, put_route = _routes()

        async with _async_documents().edit(document_id=5001) as d:
            d.title = f"🚨 {d.title}"

        assert _put_body(put_route) == {"title": "🚨 Project Overview"}

    @respx.mock
    @pytest.mark.asyncio
    async def test_a_block_that_assigns_nothing_sends_no_put(self):
        _, put_route = _routes()

        async with _async_documents().edit(document_id=5001) as d:
            pass

        assert not put_route.called
        assert d.result["title"] == "Project Overview"

    @respx.mock
    @pytest.mark.asyncio
    async def test_exception_aborts_without_put(self):
        _, put_route = _routes()

        with pytest.raises(RuntimeError, match="abort"):
            async with _async_documents().edit(document_id=5001) as d:
                d.title = "never written"
                raise RuntimeError("abort")

        assert not put_route.called


class TestAsyncReplace:
    @respx.mock
    @pytest.mark.asyncio
    async def test_sparse_replace_issues_no_get(self):
        get_route, put_route = _routes()

        await _async_documents().replace(document_id=5001, title="verbatim")

        assert not get_route.called
        assert _put_body(put_route) == {"title": "verbatim", "content": ""}

    @respx.mock
    @pytest.mark.asyncio
    async def test_replace_naming_no_member_sends_an_empty_body(self):
        _, put_route = _routes()

        await _async_documents().replace(document_id=5001)

        assert _put_body(put_route) == {}
