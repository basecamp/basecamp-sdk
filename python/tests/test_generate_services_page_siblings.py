"""The generator's page siblings (SPEC section 8, Single-Page Reads)."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from generate_services import generate_service_file, parse_operation  # noqa: E402


def _list_op(
    operation_id: str, path: str, method_name: str, *, style: str | None = "link", key: str | None = None
) -> dict:
    schema = {"type": "object"} if key else {"type": "array", "items": {"type": "object"}}
    operation: dict = {
        "operationId": operation_id,
        "parameters": [{"name": "page", "in": "query", "schema": {"type": "integer"}}],
        "responses": {"200": {"content": {"application/json": {"schema": schema}}}},
    }
    if style is not None:
        operation["x-basecamp-pagination"] = {"style": style, **({"key": key} if key else {})}
    op = parse_operation(path, "get", operation, {})
    op["method_name"] = method_name
    return op


def _service(*ops: dict) -> dict:
    return {"name": "Widgets", "operations": list(ops)}


def _sync_sibling(source: str, name: str) -> str:
    """The sync sibling's text alone: it ends at the next sync method or, as the
    class's last method, at the async class header, never running into the
    async class (whose methods are `    async def`, not `    def`)."""
    assert "\nclass Async" in source, "the async class header bounds the sync class"
    sync_class = source.split("\nclass Async", 1)[0]
    return sync_class.split(f"    def {name}(", 1)[1].split("\n    def ", 1)[0]


def test_link_operation_gets_a_page_sibling_without_max_items():
    source = generate_service_file(_service(_list_op("ListWidgets", "/{accountId}/widgets.json", "list")))
    signature = (
        "list_page(self, *, page: int | None = None, continuation: str | None = None, "
        "request_options: RequestOptions | None = None) -> Page[Any]:"
    )
    assert f"    def {signature}" in source
    assert f"    async def {signature}" in source
    sibling = _sync_sibling(source, "list_page")
    assert "max_items" not in sibling.split('"""')[0]
    assert "self._request_page(" in sibling
    assert 'operation="ListWidgets", request_options=request_options' in sibling
    compile(source, "widgets.py", "exec")


def test_wrapped_operation_sibling_returns_the_wrapper():
    source = generate_service_file(
        _service(_list_op("GetWidgetProgress", "/{accountId}/widgets/progress.json", "progress", key="events"))
    )
    sibling = _sync_sibling(source, "progress_page")
    assert sibling.startswith(
        "self, *, page: int | None = None, continuation: str | None = None, "
        "request_options: RequestOptions | None = None) -> dict[str, Any]:"
    )
    assert "request_options=request_options" in sibling
    assert "self._request_page_wrapped(" in sibling
    assert '"events",' in sibling


def test_sibling_documents_that_a_continuation_wins():
    source = generate_service_file(_service(_list_op("ListWidgets", "/{accountId}/widgets.json", "list")))
    doc = " ".join(_sync_sibling(source, "list_page").split('"""')[1].split())
    assert "A non-empty ``continuation`` wins: the filters and ``page`` given here are ignored" in doc
    assert "the continuation's own query is used" in doc
    assert "None or an empty string reads the first page" in doc
    # The Args entry says it too.
    assert "continuation: The continuation a previous page returned" in doc
    assert "A non-empty continuation wins" in doc


def test_cursor_and_unpaginated_operations_get_no_sibling():
    source = generate_service_file(
        _service(
            _list_op("PollWidgets", "/{accountId}/widgets/poll.json", "poll", style="cursor", key="events"),
            _list_op("GetWidgetFeed", "/{accountId}/widgets/feed.json", "feed", style=None),
        )
    )
    assert "_page(" not in source


def test_sibling_name_collision_is_refused():
    walking = _list_op("ListWidgets", "/{accountId}/widgets.json", "list")
    colliding = _list_op("GetWidgetsPage", "/{accountId}/widgets/page.json", "list_page", style=None)
    with pytest.raises(ValueError, match="page sibling 'list_page' of ListWidgets collides"):
        generate_service_file(_service(walking, colliding))
    # Declaration order does not matter: the existing method may come first.
    with pytest.raises(ValueError, match="collides"):
        generate_service_file(_service(colliding, walking))
