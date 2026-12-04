"""A path or query parameter whose schema names a string schema is a str.

Body members resolve their `$ref` against the document's schemas; the
parameters once did not, so a parameter naming an open enum would have been
annotated `dict`. No operation has one today; this pins the resolution so the
first one is typed as the string it is.
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from generate_services import parse_operation  # noqa: E402

SCHEMAS = {"ProjectStatus": {"type": "string", "enum": ["active", "archived"], "x-basecamp-open-enum": True}}


def _operation():
    ref = {"$ref": "#/components/schemas/ProjectStatus"}
    return {
        "operationId": "ListWidgets",
        "parameters": [
            {"name": "status", "in": "query", "schema": ref},
            {"name": "kind", "in": "path", "required": True, "schema": ref},
        ],
        "responses": {"200": {"content": {"application/json": {"schema": {"type": "object"}}}}},
    }


def test_enum_ref_parameters_are_strings():
    op = parse_operation("/{accountId}/widgets/{kind}.json", "get", _operation(), SCHEMAS)
    assert [p["type"] for p in op["query_params"]] == ["str"]
    assert [p["type"] for p in op["path_params"]] == ["str"]
