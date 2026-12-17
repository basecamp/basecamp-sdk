"""A replace fills each `explicitClears` member the caller left unset.

The generator reads `explicitClears` and `explicitClearDefaults` off the
operation's `x-basecamp-write-semantics` and emits the fill into the body
construction. These run the emitted lines, not only read them: a fill that
sends null, overrides a caller's value, or fires on an empty call fails here.

Beside each such replace it emits a non-public `_<method>_partial` that sends
exactly the members it is given; the replace fills its clears and delegates to
it. Those run the whole emitted module.
"""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from generate_services import (  # noqa: E402
    build_body_expr,
    explicit_clear_lines,
    generate_service_file,
    parse_operation,
)

SCHEMAS = {
    "ReplaceWidgetRequestContent": {
        "type": "object",
        "required": ["name"],
        "properties": {
            "name": {"type": "string"},
            "note": {"type": "string"},
            "tag_ids": {"type": "array", "items": {"type": "integer", "format": "int64"}},
            "pinned": {"type": "boolean"},
            "due_on": {"type": "string", "format": "date"},
            "starts_on": {"type": "string", "format": "date"},
            "kind": {"$ref": "#/components/schemas/WidgetKind"},
            "notify": {"type": "boolean"},
            "keep": {"type": "boolean"},
            "count": {"type": "integer"},
            "settings": {"type": "object"},
        },
    },
    "WidgetKind": {"type": "string", "enum": ["a", "b"], "x-basecamp-open-enum": True},
}

CLEARS = ["note", "tag_ids", "pinned", "due_on", "starts_on", "kind"]


def _operation(**semantics):
    return {
        "operationId": "ReplaceWidget",
        "parameters": [{"name": "widgetId", "in": "path", "required": True, "schema": {"type": "integer"}}],
        "requestBody": {
            "content": {"application/json": {"schema": {"$ref": "#/components/schemas/ReplaceWidgetRequestContent"}}}
        },
        "responses": {"200": {"content": {"application/json": {"schema": {"type": "object"}}}}},
        "x-basecamp-write-semantics": {"mode": "replace", **semantics},
    }


def _parse(**semantics):
    return parse_operation("/{accountId}/widgets/{widgetId}.json", "put", _operation(**semantics), SCHEMAS)


class _Compactor:
    @staticmethod
    def _compact(**kwargs):
        return {k: v for k, v in kwargs.items() if v is not None}


def _body_fn(op):
    """Compile the emitted fill plus body expression into a callable."""
    names = [b["python_name"] for b in op["body_params"]]
    src = [f"def body(self, {', '.join(f'{n}=None' for n in names)}):"]
    src.extend(line[4:] for line in explicit_clear_lines(op))
    src.append(f"    return {build_body_expr(op)}")
    scope: dict = {}
    exec("\n".join(src), scope)  # noqa: S102 - generator output under test
    return lambda **kw: scope["body"](_Compactor, **kw)


def test_each_unset_clear_is_spelled_from_its_type():
    body = _body_fn(_parse(explicitClears=CLEARS))
    assert body(name="w") == {
        "name": "w",
        "note": "",
        "tag_ids": [],
        "pinned": False,
        "due_on": "",
        "starts_on": "",
        "kind": "",
    }


def test_caller_values_win_and_unlisted_members_stay_off():
    body = _body_fn(_parse(explicitClears=CLEARS))
    sent = body(name="w", note="n", tag_ids=[1], pinned=True, due_on="2024-03-01", starts_on="2024-02-01", kind="b")
    assert sent == {
        "name": "w",
        "note": "n",
        "tag_ids": [1],
        "pinned": True,
        "due_on": "2024-03-01",
        "starts_on": "2024-02-01",
        "kind": "b",
    }
    # notify, keep, count and settings are not listed: never filled.
    assert set(body(name="w")) == {"name", *CLEARS}


def test_explicit_empties_are_not_refilled():
    body = _body_fn(_parse(explicitClears=CLEARS, explicitClearDefaults={"due_on": "starts_on"}))
    sent = body(name="w", pinned=False, due_on="", starts_on="2024-02-01")
    assert sent["pinned"] is False
    assert sent["due_on"] == "", "a caller's explicit clear is not replaced by the default source"


def test_default_source_is_sent_when_set():
    body = _body_fn(_parse(explicitClears=CLEARS, explicitClearDefaults={"due_on": "starts_on"}))
    assert body(name="w", starts_on="2024-02-01")["due_on"] == "2024-02-01"
    sent = body(name="w")
    assert sent["due_on"] == ""
    assert sent["starts_on"] == ""


def test_no_member_set_sends_the_body_as_is():
    body = _body_fn(_parse(explicitClears=CLEARS))
    assert body() == {}


def test_no_declaration_emits_nothing():
    assert explicit_clear_lines(_parse()) == []


def test_single_member_tuple_is_a_tuple():
    schemas = {"R": {"type": "object", "properties": {"note": {"type": "string"}}}}
    op = _operation(explicitClears=["note"])
    op["requestBody"]["content"]["application/json"]["schema"] = {"$ref": "#/components/schemas/R"}
    parsed = parse_operation("/{accountId}/widgets/{widgetId}.json", "put", op, schemas)
    body = _body_fn(parsed)
    assert body() == {}
    assert body(note="x") == {"note": "x"}


@pytest.mark.parametrize(
    ("semantics", "message"),
    [
        ({"explicitClears": ["missing"]}, "'missing', which is not a member"),
        ({"explicitClears": ["name"]}, "'name', a required member"),
        ({"explicitClears": ["count"]}, "'count', whose schema type 'integer' has no clear"),
        ({"explicitClears": ["settings"]}, "'settings', whose schema type 'object' has no clear"),
        ({"explicitClearDefaults": {"due_on": "starts_on"}}, "explicitClearDefaults without explicitClears"),
        (
            {"explicitClears": ["note"], "explicitClearDefaults": {"due_on": "starts_on"}},
            "'due_on', which explicitClears does not list",
        ),
        (
            {"explicitClears": ["due_on"], "explicitClearDefaults": {"due_on": "gone"}},
            "from 'gone', which is not a member",
        ),
        (
            {"explicitClears": ["due_on"], "explicitClearDefaults": {"due_on": "pinned"}},
            "from 'pinned', a member of another type",
        ),
        (
            {
                "explicitClears": ["due_on", "starts_on"],
                "explicitClearDefaults": {"due_on": "starts_on", "starts_on": "note"},
            },
            "itself defaulted",
        ),
    ],
)
def test_unspellable_declarations_fail_generation_naming_the_field(semantics, message):
    with pytest.raises(ValueError, match="ReplaceWidget") as info:
        _parse(**semantics)
    assert message in str(info.value)


class _Recorded:
    """What the emitted module's request helper was handed."""

    def __init__(self):
        self.calls = []


def _service_module(**semantics):
    """Exec the whole emitted service module for one replace and return its classes."""
    op = _parse(**semantics)
    op["method_name"] = "replace"
    source = generate_service_file({"name": "Widgets", "operations": [op]})
    scope: dict = {}
    exec(compile(source, "<generated widgets>", "exec"), scope)  # noqa: S102 - generator output under test
    return source, scope["WidgetsService"], scope["AsyncWidgetsService"]


def _recording(cls):
    recorded = _Recorded()

    class Recording(cls):
        def __init__(self):
            pass

        def _request(self, info, method, path, **kwargs):
            recorded.calls.append((info, method, path, kwargs))
            return {}

    return Recording(), recorded


def _async_recording(cls):
    recorded = _Recorded()

    class Recording(cls):
        def __init__(self):
            pass

        async def _request(self, info, method, path, **kwargs):
            recorded.calls.append((info, method, path, kwargs))
            return {}

    return Recording(), recorded


def test_the_partial_sibling_sends_exactly_the_members_given():
    _, sync_cls, _ = _service_module(explicitClears=CLEARS, explicitClearDefaults={"due_on": "starts_on"})
    service, recorded = _recording(sync_cls)
    service._replace_partial(widget_id=1, starts_on="2024-02-01")
    service._replace_partial(widget_id=1, note="")
    service._replace_partial(widget_id=1)
    bodies = [call[3]["json_body"] for call in recorded.calls]
    # No clear filled, no default sent, and the required `name` left out.
    assert bodies == [{"starts_on": "2024-02-01"}, {"note": ""}, {}]


def test_the_partial_sibling_keeps_the_replace_hook_identity():
    _, sync_cls, _ = _service_module(explicitClears=CLEARS)
    service, recorded = _recording(sync_cls)
    service._replace_partial(widget_id=7, note="n")
    service.replace(widget_id=7, name="w")
    (info_partial, method, path, kwargs), (info_replace, *_rest) = recorded.calls
    assert method == "PUT"
    assert info_partial == info_replace
    assert info_partial.operation == "replace"
    assert kwargs["operation"] == "ReplaceWidget"
    assert _rest[2]["operation"] == "ReplaceWidget"


def test_the_replace_still_fills_its_clears_through_the_sibling():
    _, sync_cls, _ = _service_module(explicitClears=CLEARS, explicitClearDefaults={"due_on": "starts_on"})
    service, recorded = _recording(sync_cls)
    service.replace(widget_id=1, name="w", starts_on="2024-02-01")
    assert recorded.calls[0][3]["json_body"] == {
        "name": "w",
        "note": "",
        "tag_ids": [],
        "pinned": False,
        "due_on": "2024-02-01",
        "starts_on": "2024-02-01",
        "kind": "",
    }


async def _run_async(cls):
    service, recorded = _async_recording(cls)
    await service._replace_partial(widget_id=1, pinned=False)
    await service.replace(widget_id=1, name="w")
    return [call[3]["json_body"] for call in recorded.calls]


def test_the_async_twin_matches():
    import asyncio

    _, _, async_cls = _service_module(explicitClears=CLEARS)
    bodies = asyncio.run(_run_async(async_cls))
    assert bodies == [
        {"pinned": False},
        {"name": "w", "note": "", "tag_ids": [], "pinned": False, "due_on": "", "starts_on": "", "kind": ""},
    ]


def test_the_sibling_is_non_public_and_takes_the_required_member_as_optional():
    source, sync_cls, async_cls = _service_module(explicitClears=CLEARS)
    assert "def _replace_partial(" in source
    assert "def replace_partial(" not in source
    import inspect

    for cls in (sync_cls, async_cls):
        signature = inspect.signature(cls._replace_partial)
        assert signature.parameters["name"].default is None
        assert inspect.signature(cls.replace).parameters["name"].default is inspect.Parameter.empty


def test_no_declaration_emits_no_sibling():
    source, _, _ = _service_module()
    assert "_partial" not in source
