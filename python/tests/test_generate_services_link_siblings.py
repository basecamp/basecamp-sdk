"""The generator's link siblings (SPEC section 24, Link Siblings) and link types."""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from generate_services import generate_service_file, parse_operation  # noqa: E402

_spec = importlib.util.spec_from_file_location(
    "generate_types", Path(__file__).parent.parent / "scripts" / "generate_types.py"
)
assert _spec and _spec.loader
generate_types = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(generate_types)


def _op(
    operation_id: str,
    method: str,
    path: str,
    method_name: str,
    *,
    action: dict | None = None,
    body: dict | None = None,
    query: str = "",
    pagination: bool = False,
    returns: bool = False,
) -> dict:
    operation: dict = {
        "operationId": operation_id,
        "parameters": [{"name": "widgetId", "in": "path", "required": True, "schema": {"type": "integer"}}],
        "responses": {"200": {"content": {"application/json": {"schema": {"type": "object"}}}}}
        if returns
        else {"204": {}},
    }
    if query:
        operation["parameters"].append(
            {"name": "q", "in": "query", "required": query == "required", "schema": {"type": "string"}}
        )
    if body:
        operation["requestBody"] = {"content": {"application/json": {"schema": body}}}
    if pagination:
        operation["x-basecamp-pagination"] = {"style": "link"}
        operation["responses"] = {"200": {"content": {"application/json": {"schema": {"type": "array", "items": {}}}}}}
    if action is not None:
        operation["x-basecamp-link-action"] = action
    op = parse_operation(path, method, operation, {})
    op["method_name"] = method_name
    return op


def _service(*ops: dict) -> dict:
    return {"name": "Widgets", "operations": list(ops)}


ACTION = {"kind": "Widget", "pathSuffix": "widgets/*/poke"}


def test_an_action_gets_a_sync_and_async_sibling():
    op = _op(
        "PokeWidget",
        "post",
        "/{accountId}/widgets/{widgetId}/poke.json",
        "poke",
        action=ACTION,
        body={"type": "object", "properties": {"hard": {"type": "boolean"}}, "required": ["hard"]},
        returns=True,
    )
    source = generate_service_file(_service(op))
    assert "from basecamp.generated.types import WidgetLink" in source
    sig = "poke_by_link(self, link: WidgetLink, *, hard: bool, request_options: RequestOptions | None = None)"
    assert f"    def {sig} -> dict[str, Any]:" in source
    assert f"    async def {sig} -> dict[str, Any]:" in source
    sibling = source.split("    def poke_by_link(", 1)[1].split("\n    def ", 1)[0]
    assert 'url = self._link_url(link, kind="Widget", path_suffix="widgets/*/poke")' in sibling
    # The id method's request path, the link's URL as its path, the operation id as the retry key.
    assert "self._request(" in sibling
    assert 'OperationInfo(service="widgets", operation="poke", is_mutation=True)' in sibling
    assert '"POST",' in sibling and "url," in sibling
    assert "json_body=self._compact(hard=hard)" in sibling
    assert 'operation="PokeWidget"' in sibling
    # The caller's per-call options ride the same call, so they reach whatever executes it (SPEC section 13).
    assert "request_options=request_options" in sibling
    # Validation precedes the request (and so the operation hooks the request helper fires).
    assert sibling.index("self._link_url(") < sibling.index("self._request(")
    compile(source, "widgets.py", "exec")


def test_no_action_no_sibling_and_no_import():
    source = generate_service_file(
        _service(_op("PokeWidget", "post", "/{accountId}/widgets/{widgetId}/poke.json", "poke"))
    )
    assert "_by_link" not in source
    assert "generated.types" not in source


def test_sibling_name_collision_is_refused_in_either_order():
    acting = _op("PokeWidget", "post", "/{accountId}/widgets/{widgetId}/poke.json", "poke", action=ACTION)
    colliding = _op("PokeWidgetByLink", "post", "/{accountId}/widgets/{widgetId}/poke2.json", "poke_by_link")
    with pytest.raises(ValueError, match="link sibling 'poke_by_link' of PokeWidget collides"):
        generate_service_file(_service(acting, colliding))
    with pytest.raises(ValueError, match="collides"):
        generate_service_file(_service(colliding, acting))


def test_two_actions_with_one_sibling_name_are_refused():
    a = _op("PokeWidget", "post", "/{accountId}/widgets/{widgetId}/poke.json", "poke", action=ACTION)
    b = _op("PokeWidgetAgain", "delete", "/{accountId}/widgets/{widgetId}/poke.json", "poke", action=ACTION)
    with pytest.raises(ValueError, match="collides"):
        generate_service_file(_service(a, b))


@pytest.mark.parametrize(
    ("kwargs", "message"),
    [
        ({"query": "required"}, "a required query parameter"),
        ({"pagination": True}, "auto-pagination"),
    ],
)
def test_an_action_the_sibling_cannot_send_whole_is_refused(kwargs, message):
    with pytest.raises(ValueError, match=message):
        _op("ListWidgets", "get", "/{accountId}/widgets/{widgetId}/poke.json", "list", action=ACTION, **kwargs)


def test_a_sibling_leaves_out_an_optional_query():
    path = "/{accountId}/widgets/{widgetId}/poke.json"
    op = _op("GetWidget", "get", path, "get", action=ACTION, query="optional", returns=True)
    source = generate_service_file(_service(op)).split("class Async", 1)[0]
    by_id, by_link = source.split("def get_by_link(", 1)
    assert "q: str | None = None" in by_id and "params=" in by_id
    assert "q: str" not in by_link and "params=" not in by_link


@pytest.mark.parametrize(
    "action",
    [
        {"pathSuffix": "x"},
        {"kind": "widget", "pathSuffix": "x"},
        {"kind": "Widget"},
        {"kind": "Widget", "pathSuffix": "/x"},
        "Widget",
    ],
)
def test_a_malformed_action_is_refused(action):
    with pytest.raises(ValueError):
        _op("PokeWidget", "post", "/{accountId}/widgets/{widgetId}/poke.json", "poke", action=action)


def _types_spec(member_kind: str | None, action_kind: str | None, schemas: dict | None = None) -> dict:
    props = {"widget_url": {"type": "string", **({"x-basecamp-link": {"kind": member_kind}} if member_kind else {})}}
    op = {
        "operationId": "PokeWidget",
        **({"x-basecamp-link-action": {"kind": action_kind, "pathSuffix": "poke"}} if action_kind else {}),
    }
    return {
        "components": {"schemas": {"Widget": {"type": "object", "properties": props}, **(schemas or {})}},
        "paths": {"/{accountId}/poke": {"post": op}},
    }


def test_link_kinds_are_the_union_of_members_and_actions():
    assert generate_types.link_kinds(_types_spec("Widget", "Widget")) == ["Widget"]
    assert generate_types.link_kinds(_types_spec(None, "Widget")) == ["Widget"]


def test_a_carried_kind_no_operation_acts_on_is_refused():
    with pytest.raises(SystemExit, match="no operation acts on it"):
        generate_types.link_kinds(_types_spec("Widget", None))


def test_a_link_type_shadowing_a_schema_is_refused():
    with pytest.raises(SystemExit, match="collides with the schema"):
        generate_types.link_kinds(_types_spec("Widget", "Widget", {"WidgetLink": {"type": "object"}}))


def test_a_link_member_is_annotated_with_its_kind():
    schema = {"type": "string", "x-basecamp-link": {"kind": "Bookmark"}}
    assert generate_types.schema_to_type(schema, {}, optional=True) == "NotRequired[BookmarkLink]"
    assert generate_types.schema_to_type({**schema, "type": ["string", "null"]}, {}) == "BookmarkLink | None"
