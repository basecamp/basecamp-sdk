"""Shared helpers for the Python code generators (generate_services.py,
generate_types.py)."""

from __future__ import annotations

import json
import os
import re
from collections.abc import Iterator, Sequence
from pathlib import Path


def escape_py_string(value: str) -> str:
    """Escape arbitrary text for safe interpolation into a Python string or
    docstring literal.

    Escapes backslashes, double-quotes (so the text can't close a triple-quoted
    docstring), and the control characters that would otherwise split the
    emitted source line or form an invalid escape (e.g. a lone ``\\u``). Any
    remaining C0 control or DEL is dropped — a literal NUL in particular makes
    the whole module uncompilable ("source code string cannot contain null
    bytes"). The result stays on one line and is syntactically valid for any
    input, so a deprecation reason sourced from a multi-line OpenAPI
    description can't break the generated module.
    """
    value = (
        value.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")
    )
    return re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]", "", value)


def is_clearable_id(where: str, schema: dict, *, required: bool) -> bool:
    """Whether a request member needs a type wider than its schema's to spell
    the ``""`` that clears it: an integer marked ``x-basecamp-clearable``
    (SPEC.md section 18). A clearable string (a date) already takes ``""``.

    Fails generation, naming ``where``, for a clearable member of any other
    type, and for a required one, which could never be left alone.
    """
    if "x-basecamp-clearable" not in schema:
        return False
    if required:
        raise ValueError(f"{where}: x-basecamp-clearable on a required member, which can never be left alone")
    if schema.get("type") not in ("string", "integer"):
        raise ValueError(f"{where}: x-basecamp-clearable is supported on a string or an integer only")
    return schema["type"] == "integer"


# --- Path Item walking (basecamp-sdk#925) -----------------------------------
#
# A Path Item Object is read by EXCLUSION. Its non-operation fields are a
# closed, spec-defined set and its extensions are ``x-`` prefixed, so every
# OTHER field is an operation. Enumerating the verbs instead is the defect this
# replaces: Smithy's ``@http`` trait takes the method as a free-form string it
# "will use literally and will perform no validation on", so a model author
# writing ``method: "HEAD"`` produced a valid model, a valid ``openapi.json``,
# and no method on any client — the verb was not in the list, so the operation
# was stepped over in silence.

NON_OPERATION_FIELDS = frozenset({"summary", "description", "servers", "parameters"})

# The self-test points this at a crafted declaration to prove the bound is sourced
# from the shared file rather than a private literal; production runs never set it.
VERB_PATTERN = re.compile(r"[a-z]+")

GENERATED_VERBS_FILE = Path(
    os.environ.get(
        "BASECAMP_GENERATED_VERBS",
        Path(__file__).resolve().parent.parent.parent / "spec" / "generated-verbs.json",
    )
)


def generated_verbs() -> tuple[str, ...]:
    """The ordered HTTP methods the SDK generators emit.

    One declaration for all six SDKs; see ``spec/generated-verbs.json`` for why
    it is a policy rather than six per-language capabilities.
    """
    try:
        declaration = json.loads(GENERATED_VERBS_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise SystemExit(
            f"Error: cannot read the generated-verb declaration {GENERATED_VERBS_FILE}: {error}"
        ) from error
    verbs = declaration.get("verbs")
    # An HTTP method is a TOKEN, so the rule is a positive character class rather
    # than a blankness predicate: ``[a-z]+``, identical in all six loaders. Two
    # review rounds chased "blank" across languages and the next disagreement was
    # guaranteed, because every language defines whitespace differently. A closed
    # positive rule has no such seam.
    if (
        not isinstance(verbs, list)
        or not verbs
        or not all(isinstance(v, str) and VERB_PATTERN.fullmatch(v) for v in verbs)
    ):
        raise SystemExit(
            f"Error: {GENERATED_VERBS_FILE} must declare a non-empty `verbs` array of lowercase "
            "ASCII method names (/[a-z]+/)."
        )
    return tuple(verbs)


def iter_operations(
    path: str, path_item: object, emittable: Sequence[str] | None = None
) -> Iterator[tuple[str, dict]]:
    """Yield ``(verb, operation)`` for every operation in one path item.

    ``emittable`` bounds what the caller can RENDER, and is checked after
    discovery: an operation on any other verb stops the run by name rather than
    being dropped. Pass ``None`` from a caller that is verb-agnostic (the
    metadata extractors key everything on operationId).

    Visit order follows ``generated_verbs()`` so emitted output stays
    byte-stable; a verb outside it sorts deterministically to the end by name,
    which is ordering, not membership.
    """
    order = generated_verbs()

    if not isinstance(path_item, dict):
        raise SystemExit(
            f"Error: openapi.json path {path} is a {type(path_item).__name__}, not a path item object."
        )

    # A `$ref` path item points at operations this walk cannot see without
    # resolving the reference. Skipping it is the same silent under-count the
    # exclusion walk exists to prevent, so refuse instead.
    if "$ref" in path_item:
        raise SystemExit(
            f"Error: openapi.json path {path} is a $ref to {path_item['$ref']!r}. Resolving a "
            "path-item reference is not implemented, and skipping it would hide every operation "
            "behind it from the SDK."
        )

    # OpenAPI 3.2's ``additionalOperations`` is a MAP of method to Operation, not
    # an operation. Read as one it carries no operationId, so a verb-agnostic
    # caller would drop every operation inside it without saying so. Refuse by
    # name until the walk learns the map shape.
    if "additionalOperations" in path_item:
        raise SystemExit(
            f"Error: openapi.json path {path} declares `additionalOperations`, which OpenAPI 3.2 "
            "defines as a map of method to Operation. This walk reads a path-item field as a "
            "single operation, so it would drop every operation inside it. Teach the walk the map "
            "shape, or take the field out of the spec."
        )

    fields = [
        field
        for field in path_item
        if field not in NON_OPERATION_FIELDS and not field.startswith("x-")
    ]
    fields.sort(key=lambda f: (order.index(f) if f in order else len(order), f))

    for field in fields:
        operation = path_item[field]
        if not isinstance(operation, dict):
            raise SystemExit(
                f"Error: openapi.json path {path} field {field!r} is a "
                f"{type(operation).__name__}, which is neither a known non-operation field nor an "
                "operation object. If a later OpenAPI version added it, add it to "
                "NON_OPERATION_FIELDS with a reason."
            )
        if emittable is not None and field not in emittable:
            op_id = operation.get("operationId", "(no operationId)")
            raise SystemExit(
                f"Error: openapi.json declares {field.upper()} {path} ({op_id}), and this "
                f"generator emits only {'/'.join(v.upper() for v in emittable)}. Generating the "
                "rest of the SDK without it would drop the operation from every client in "
                "silence, which is the failure basecamp-sdk#925 closed. Give the runtime a "
                f"{field} helper and add {field!r} to spec/generated-verbs.json (read that file "
                "first — the other five SDKs need the same helper), or take the operation out of "
                "the Smithy model."
            )
        # An operation has to be IDENTIFIABLE. OpenAPI lets operationId be
        # omitted, and every walker here used to step over one that was — a
        # silent drop of a real operation, which is basecamp-sdk#925 wearing a
        # different field.
        op_id = operation.get("operationId")
        if not isinstance(op_id, str) or not op_id:
            raise SystemExit(
                f"Error: openapi.json declares {field.upper()} {path} with no operationId. "
                "Everything downstream is keyed by it, and skipping the operation would drop it "
                "from the SDK in silence."
            )
        yield field, operation


OPEN_ENUM = "x-basecamp-open-enum"


def _open_enum_wrapper(any_of: object) -> bool:
    if not (isinstance(any_of, list) and len(any_of) == 2):
        return False
    known, open_ = any_of
    return (
        isinstance(known, dict)
        and sorted(known) == ["enum", "type"]
        and isinstance(known["type"], str)
        and isinstance(known["enum"], list)
        and len(known["enum"]) > 0
        and isinstance(open_, dict)
        and list(open_) == ["type"]
        and open_["type"] == known["type"]
    )


def collapse_open_enum(name: str, schema: object) -> object:
    """One schema read back as one enum; raises ValueError on a malformed wrapper."""
    if not isinstance(schema, dict):
        return schema
    if schema.get(OPEN_ENUM) is not True:
        if _open_enum_wrapper(schema.get("anyOf")):
            raise ValueError(f"{name}: anyOf [enum, string] without {OPEN_ENUM}: true")
        return schema
    if "anyOf" not in schema:
        return schema
    if "enum" in schema or "type" in schema or not _open_enum_wrapper(schema["anyOf"]):
        raise ValueError(
            f"{name}: {OPEN_ENUM} wrapper must be exactly anyOf [{{type, enum}}, {{type}}] "
            "of one type, with no type or enum beside it"
        )
    known = schema["anyOf"][0]
    out: dict = {"type": known["type"]}
    out.update((k, v) for k, v in schema.items() if k not in ("anyOf", OPEN_ENUM))
    out["enum"] = known["enum"]
    out[OPEN_ENUM] = True
    return out


def collapse_open_enums(spec: dict) -> dict:
    """The document with every component open enum read back as one enum (SPEC.md §10, Open Enums).

    openapi.json writes an open enum as ``anyOf: [{type, enum}, {type}]`` beside
    ``x-basecamp-open-enum: true``, the form generators outside this repo decode a
    new value with. Every generator here reads the document through this collapse,
    so its output does not depend on which form the document uses. The contract each
    language's collapse meets is openapi-consumers/open-enum-collapse.json. The input
    is not modified.
    """
    schemas = (spec.get("components") or {}).get("schemas")
    if not isinstance(schemas, dict):
        return spec
    collapsed = {name: collapse_open_enum(name, schema) for name, schema in schemas.items()}
    return {**spec, "components": {**spec["components"], "schemas": collapsed}}
