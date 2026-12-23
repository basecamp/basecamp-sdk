"""How the generators read ``x-basecamp-clearable`` (SPEC.md section 18).

An optional integer member gains the ``""`` that clears it, in the method
signature and in the request TypedDict alike; a string already takes ``""`` and
keeps its type.
"""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from generate_services import generate_service_file, parse_operation  # noqa: E402
from generate_types import schema_to_type  # noqa: E402

CLEARABLE = {"x-basecamp-clearable": {}}


def _parse(properties, required=()):
    schemas = {"UpdateWidgetRequestContent": {"type": "object", "properties": properties, "required": list(required)}}
    ref = {"$ref": "#/components/schemas/UpdateWidgetRequestContent"}
    operation = {
        "operationId": "UpdateWidget",
        "requestBody": {"content": {"application/json": {"schema": ref}}},
        "responses": {"200": {"content": {"application/json": {"schema": {"type": "object"}}}}},
    }
    return parse_operation("/{accountId}/widgets.json", "put", operation, schemas)


def _module(properties):
    return generate_service_file({"name": "Widgets", "operations": [_parse(properties)]})


def test_a_clearable_integer_takes_the_empty_string_sync_and_async():
    code = _module(
        {
            "owner_id": {"type": "integer", **CLEARABLE},
            "shelf_id": {"type": "integer"},
            "due_on": {"type": "string", "format": "date", **CLEARABLE},
        }
    )
    assert code.count('owner_id: int | Literal[""] | None = None') == 2
    assert code.count("shelf_id: int | None = None") == 2
    assert code.count("due_on: str | None = None") == 2
    assert code.count('owner_id: The owner id. Unset leaves it unchanged, an id sets it, and "" removes it.') == 2
    assert "from typing import Any, Literal\n" in code


def test_a_module_with_no_clearable_integer_imports_no_literal():
    assert "Literal" not in _module({"due_on": {"type": "string", **CLEARABLE}})


@pytest.mark.parametrize(
    ("prop", "required", "message"),
    [
        ({"type": "integer", **CLEARABLE}, ["owner_id"], "required member"),
        ({"type": "boolean", **CLEARABLE}, [], "string or an integer only"),
    ],
)
def test_a_clearable_member_with_no_way_to_say_all_three_is_refused(prop, required, message):
    with pytest.raises(ValueError, match=rf"UpdateWidgetRequestContent\.owner_id: .*{message}"):
        _parse({"owner_id": prop}, required)


def test_the_typed_dict_member_takes_the_empty_string():
    assert schema_to_type({"type": "integer", **CLEARABLE}, {}, optional=True) == 'NotRequired[int | Literal[""]]'
    assert schema_to_type({"type": "integer"}, {}, optional=True) == "NotRequired[int]"
