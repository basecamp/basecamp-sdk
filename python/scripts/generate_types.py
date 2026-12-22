#!/usr/bin/env python3
"""Generates TypedDict classes from OpenAPI response schemas.

Usage: python scripts/generate_types.py [--openapi ../openapi.json] [--output src/basecamp/generated/types.py]
"""
from __future__ import annotations

import json
import keyword
import re
import sys
from pathlib import Path

# Make the shared generator helper importable whether this file is run as a
# script (its dir is already sys.path[0]) or loaded via importlib in tests.
sys.path.insert(0, str(Path(__file__).parent))
from gen_common import collapse_open_enums, escape_py_string  # noqa: E402

# Python keywords that can't be used as field names in TypedDicts
PYTHON_KEYWORDS = set(keyword.kwlist)


def escape_docstring(text: str) -> str:
    """One docstring body: backslashes escaped, a triple quote broken up, and
    each line after the first indented to the class body."""
    text = text.replace("\\", "\\\\").replace('"""', '\\"\\"\\"').rstrip()
    if text.endswith('"'):
        text += " "
    return "\n    ".join(line.rstrip() for line in text.splitlines())


def _wants_system_label(prop_name: str, prop: dict, props: dict) -> bool:
    """Whether to inject the synthetic ``system_label`` companion field.

    System actors (e.g. LocalPerson) carry a non-numeric label in their ``id``,
    surfaced as ``system_label``. Inject it only for the ``id`` field (not any
    other FlexibleInt64 property), and never when the schema already declares a
    real ``system_label`` property — otherwise the TypedDict would get a
    duplicate key.
    """
    return (
        prop_name == "id"
        and "FlexibleInt64" in str(prop.get("x-go-type", ""))
        and "system_label" not in props
    )


def quote_schema_refs(py_type: str, schema_names: set[str]) -> str:
    """Quote whole-word schema-name identifiers in a type annotation as forward
    references, leaving qualifiers (NotRequired, Optional, list) and builtins
    (str, int, bool, Any, None) bare. Used only for functional-syntax TypedDicts,
    where the value expressions are evaluated eagerly: the qualifier must stay
    live so required/optional keys resolve correctly, while a schema defined later
    in the file must be deferred to avoid NameError.
    """

    def repl(m: re.Match) -> str:
        tok = m.group(0)
        return f'"{tok}"' if tok in schema_names else tok

    return re.sub(r"[A-Za-z_][A-Za-z0-9_]*", repl, py_type)


# Server-provided links (SPEC section 24). A string member carrying
# `x-basecamp-link: {kind}` is annotated with that kind's NewType; an operation
# carrying `x-basecamp-link-action: {kind, pathSuffix}` acts on links of it.
LINK_EXTENSION = "x-basecamp-link"
LINK_ACTION_EXTENSION = "x-basecamp-link-action"

_LINK_KIND = re.compile(r"^[A-Z][A-Za-z0-9]*$")


def link_type_name(kind: str) -> str:
    """The NewType a kind is spelled as: `Bookmark` -> `BookmarkLink`."""
    return f"{kind}Link"


def _link_kind_of(schema: dict) -> str | None:
    ext = schema.get(LINK_EXTENSION)
    return ext.get("kind") if isinstance(ext, dict) else None


def link_kinds(spec: dict) -> list[str]:
    """Every link kind the spec names, sorted: carried by a member or acted on by an operation.

    Exits, before anything is written, on a kind it cannot emit: a malformed
    name, a NewType name that would shadow a schema or one of the module's
    imports, or a kind a member carries that no operation acts on (its typed
    value would have nowhere to go).
    """
    schemas = spec.get("components", {}).get("schemas", {})
    carried: dict[str, list[str]] = {}
    for name in sorted(schemas):
        for prop, prop_schema in sorted((schemas[name].get("properties") or {}).items()):
            if LINK_EXTENSION not in prop_schema:
                continue
            kind = _link_kind_of(prop_schema)
            if not isinstance(kind, str):
                raise SystemExit(f"Error: {name}.{prop}: {LINK_EXTENSION} has no kind")
            types = prop_schema.get("type")
            if types != "string" and not (isinstance(types, list) and "string" in types):
                raise SystemExit(f"Error: {name}.{prop}: {LINK_EXTENSION} on a non-string member")
            carried.setdefault(kind, []).append(f"{name}.{prop}")

    acted: set[str] = set()
    for path_item in spec.get("paths", {}).values():
        for op in path_item.values():
            if isinstance(op, dict) and isinstance(op.get(LINK_ACTION_EXTENSION), dict):
                kind = op[LINK_ACTION_EXTENSION].get("kind")
                if not isinstance(kind, str):
                    raise SystemExit(f"Error: {op.get('operationId')}: {LINK_ACTION_EXTENSION} has no kind")
                acted.add(kind)

    for kind in sorted(set(carried) - acted):
        raise SystemExit(
            f"Error: link kind {kind} is carried by {', '.join(carried[kind])} but no operation acts on it"
        )
    kinds = sorted(set(carried) | acted)
    for kind in kinds:
        type_name = link_type_name(kind)
        if not _LINK_KIND.match(kind):
            raise SystemExit(f"Error: link kind {kind!r} is not a PascalCase identifier")
        if type_name in schemas:
            raise SystemExit(f"Error: link type {type_name} collides with the schema of the same name")
        if type_name in TYPING_IMPORTS or type_name == "LINK_TYPES":
            raise SystemExit(f"Error: link type {type_name} collides with a name the generated module defines")
    return kinds


def schema_to_type(schema: dict, schemas: dict, *, optional: bool = False) -> str:
    # OpenAPI 3.1 nullable union: `type: ["string", "null"]`. Resolve the
    # non-null base type (which may itself be a FlexInt dimension) and union it
    # with None so present-but-null values are typed.
    schema_type = schema.get("type")
    if isinstance(schema_type, list) and "null" in schema_type:
        non_null = [t for t in schema_type if t != "null"]
        base_schema = {**schema, "type": non_null[0] if non_null else None}
        base = schema_to_type(base_schema, schemas)
        t = f"{base} | None"
        return f"NotRequired[{t}]" if optional else t

    # Required-and-nullable object member: `anyOf: [$ref, {type: "null"}]` —
    # the OpenAPI 3.1 spelling of a present-but-nullable reference. Resolve the
    # referenced model and union it with None.
    any_of = schema.get("anyOf")
    if isinstance(any_of, list) and len(any_of) == 2:
        ref_member = next((m for m in any_of if "$ref" in m), None)
        null_member = next((m for m in any_of if m.get("type") == "null"), None)
        if ref_member and null_member:
            base = schema_to_type(ref_member, schemas)
            t = f"{base} | None"
            return f"NotRequired[{t}]" if optional else t

    # types.FlexInt dimensions (rich-text attachment / upload width & height)
    # arrive float-spelled (1024.0) and Python's raw response.json() preserves
    # the float — there is no int-coercion layer — so the honest static type is
    # int | float. ("FlexibleInt64" for Person id does not contain the substring
    # "FlexInt", so the two markers never collide.)
    if "FlexInt" in str(schema.get("x-go-type", "")):
        t = "int | float"
    elif "$ref" in schema:
        ref_name = schema["$ref"].rsplit("/", 1)[-1]
        ref_schema = schemas.get(ref_name, {})
        # An open enum (SPEC.md §10, Open Enums) is its StrEnum or any str: the
        # dict a read returns holds the raw string, known or not.
        if ref_schema.get("enum"):
            t = f"{ref_name} | str"
        else:
            t = ref_name
    elif schema.get("x-basecamp-date-or-date-time") is True:
        # A schedule-entry bound: a bare date or an instant, kept verbatim.
        t = DATE_OR_DATE_TIME_ALIAS
    elif schema.get("type") == "string" and schema.get("format") == "date-time":
        t = DATE_TIME_ALIAS
    elif schema.get("type") == "string" and schema.get("format") == "date":
        t = DATE_ALIAS
    elif schema.get("type") == "array":
        items = schema.get("items", {})
        inner = schema_to_type(items, schemas)
        t = f"list[{inner}]"
    elif schema.get("type") == "integer":
        # A clearable id also takes the "" that clears it (SPEC.md section 18).
        t = 'int | Literal[""]' if "x-basecamp-clearable" in schema else "int"
    elif schema.get("type") == "number":
        t = "float"
    elif schema.get("type") == "boolean":
        t = "bool"
    elif schema.get("type") == "string" and _link_kind_of(schema):
        t = link_type_name(_link_kind_of(schema))  # type: ignore[arg-type]
    elif schema.get("type") == "string":
        t = "str"
    elif schema.get("type") == "object":
        t = "dict[str, Any]"
    else:
        t = "Any"

    # Nullable schemas carry an explicit null value on the wire (e.g. a
    # rich-text attachment's width/height for non-image blobs). Preserve that
    # in the static type as Optional so a present None is captured, not just an
    # absent key.
    if schema.get("nullable") is True:
        t = f"Optional[{t}]"

    if optional:
        return f"NotRequired[{t}]"
    return t


# The names the generated module imports from typing. A deprecated alias may not
# rebind one of them.
TYPING_IMPORTS = ("Any", "Literal", "NewType", "NotRequired", "Optional", "TypeAlias", "TypedDict")

# Dates stay the JSON string a read returns (SPEC.md §10, Date/Time Fields);
# these aliases of str carry the wire format into the TypedDict annotations.
DATE_TIME_ALIAS = "DateTimeString"
DATE_ALIAS = "DateString"
DATE_OR_DATE_TIME_ALIAS = "DateOrDateTimeString"
DATE_ALIASES = (
    (DATE_TIME_ALIAS, "An instant: RFC 3339 date-time (format: date-time), e.g. 2022-10-28T08:23:58.169Z."),
    (DATE_ALIAS, "A calendar date: RFC 3339 full-date (format: date), e.g. 2024-02-29. Not an instant."),
    (
        DATE_OR_DATE_TIME_ALIAS,
        "A schedule-entry bound: a bare date for an all-day entry, an instant otherwise. Kept verbatim.",
    ),
)

# The names the module defines besides the schemas themselves.
RESERVED_NAMES = (*TYPING_IMPORTS, "StrEnum", *(name for name, _ in DATE_ALIASES))


def enum_member_name(value: str) -> str:
    """The StrEnum member a value is spelled as: words split at any run of
    non-alphanumerics (``::``, ``_``) and at camel-case boundaries, upcased
    and joined with ``_``. "Chat::Lines::RichText" -> CHAT_LINES_RICH_TEXT,
    "company_hq" -> COMPANY_HQ. The same rule as the Ruby generator's constants.
    """
    spaced = re.sub(r"([a-z\d])([A-Z])", r"\1 \2", value)
    spaced = re.sub(r"([A-Z]+)([A-Z][a-z])", r"\1 \2", spaced)
    words = [w for w in re.split(r"[^A-Za-z0-9]+", spaced) if w]
    name = "_".join(words).upper()
    return name if re.match(r"[A-Z]", name) else f"V_{name}"


def open_enums(schemas: dict) -> list[tuple[str, dict]]:
    """Every open enum as (name, schema), sorted by name.

    Exits on one this generator cannot place: one not marked open (every enum
    the spec emits is), one whose values are not all strings, a name the
    module already binds, or two values that spell the same member.
    """
    enums = []
    for name in sorted(schemas):
        schema = schemas[name]
        if not (isinstance(schema, dict) and isinstance(schema.get("enum"), list)):
            continue
        values = schema["enum"]
        members = [enum_member_name(v) for v in values if isinstance(v, str)]
        dupes = sorted({m for m in members if members.count(m) > 1})
        if schema.get("x-basecamp-open-enum") is not True:
            problem = "not marked x-basecamp-open-enum; every enum is open (SPEC.md §10, Open Enums)"
        elif schema.get("type") != "string" or len(members) != len(values):
            problem = "only string enums are supported"
        elif name in RESERVED_NAMES:
            problem = f"{name} collides with a name the generated module defines"
        elif dupes:
            problem = f"values spell the same member: {', '.join(dupes)}"
        else:
            enums.append((name, schema))
            continue
        raise SystemExit(f"Error: enum {name}: {problem}")
    return enums

DEPRECATED_ALIAS_KEYS = {"$ref", "deprecated", "description", "x-deprecated-reason"}


def _emits_typeddict(schema: object) -> bool:
    """Whether main() emits a TypedDict for this component."""
    return isinstance(schema, dict) and schema.get("type") == "object" and bool(schema.get("properties"))


def _is_deprecated_alias(schema: object) -> bool:
    """A component that is nothing but a deprecated ``$ref``: a rename kept for
    compatibility, e.g. CardStep -> Subtask. ``deprecated`` must be the JSON
    boolean true (``is True``, as in every other generator), so ``1`` or
    ``"false"`` is not an alias."""
    return (
        isinstance(schema, dict)
        and schema.get("deprecated") is True
        and isinstance(schema.get("$ref"), str)
        and not set(schema) - DEPRECATED_ALIAS_KEYS
    )


def deprecated_aliases(schemas: dict) -> list[tuple[str, str]]:
    """Every deprecated alias as (alias, target), sorted by alias.

    Exits on one this generator cannot place, the same cases every SDK generator
    refuses: a missing target, an alias of an alias (rejected, not resolved), a
    target that is not a generated TypedDict (an enum or a scalar), and a name
    that would rebind one of the module's imports.
    """
    aliases = []
    for name in sorted(schemas):
        schema = schemas[name]
        if not _is_deprecated_alias(schema):
            continue
        target = schema["$ref"].rsplit("/", 1)[-1]
        if target not in schemas:
            problem = "target schema does not exist"
        elif _is_deprecated_alias(schemas[target]):
            problem = f"target is itself a deprecated alias; point {name} at the model directly"
        elif not _emits_typeddict(schemas[target]):
            problem = "target is not an object model (no TypedDict is generated for it)"
        elif name in RESERVED_NAMES:
            problem = f"{name} collides with an existing name the generated module imports"
        else:
            aliases.append((name, target))
            continue
        raise SystemExit(f"Error: deprecated alias {name} -> {target}: {problem}")
    return aliases


def main() -> None:
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--openapi", default=str(Path(__file__).parent.parent.parent / "openapi.json"))
    parser.add_argument("--output", default=str(Path(__file__).parent.parent / "src" / "basecamp" / "generated" / "types.py"))
    args = parser.parse_args()

    with open(args.openapi, encoding="utf-8") as f:
        spec = collapse_open_enums(json.load(f))

    schemas = spec.get("components", {}).get("schemas", {})
    # Validated before anything is written, so a refusal leaves types.py as it was.
    aliases = deprecated_aliases(schemas)
    enums = open_enums(schemas)
    enum_names = {name for name, _ in enums}
    kinds = link_kinds(spec)

    lines: list[str] = [
        "# @generated from OpenAPI spec — do not edit manually",
        "",
        "from __future__ import annotations",
        "",
        "from enum import StrEnum",
        f"from typing import {', '.join(TYPING_IMPORTS)}",
        "",
    ]

    for alias, doc in DATE_ALIASES:
        lines.append("")
        lines.append(f"{alias}: TypeAlias = str")
        lines.append(f'"""{doc}"""')

    # Open enums (SPEC.md §10, Open Enums), before every TypedDict that names
    # them. A read keeps the raw string, so a TypedDict member is `Enum | str`:
    # a known value compares equal to its member, and one BC3 added later is
    # still the string it sent. Pass a member or any string on the way in.
    for name, schema in enums:
        lines.append("")
        lines.append("")
        lines.append(f"class {name}(StrEnum):")
        description = schema.get("description") or f"{name} (open enum)."
        lines.append(f'    """{escape_docstring(description)}"""')
        lines.append("")
        for value in schema["enum"]:
            lines.append(f"    {enum_member_name(value)} = {json.dumps(value)}")

    # Link values come first: a functional TypedDict (e.g. Forward, for its
    # `from` key) evaluates its annotations eagerly, and Forward carries links.
    lines.append("")
    lines.append("# Server-provided links (SPEC section 24): one type per kind, the URL string")
    lines.append("# exactly as received. Construct one from a persisted string with")
    lines.append('# `BookmarkLink("https://...")`.')
    for kind in kinds:
        type_name = link_type_name(kind)
        lines.append(f'{type_name} = NewType("{type_name}", str)')
    lines.append("")
    lines.append("# Every link type by its kind, as the spec names it.")
    lines.append("LINK_TYPES: dict[str, Any] = {")
    for kind in kinds:
        lines.append(f'    "{kind}": {link_type_name(kind)},')
    lines.append("}")

    # Emit type aliases for map schemas (object with additionalProperties, no properties)
    for sname in sorted(schemas):
        schema = schemas[sname]
        if schema.get("type") == "object" and not schema.get("properties") and schema.get("additionalProperties"):
            val_type = schema_to_type(schema["additionalProperties"], schemas)
            lines.append(f"\n{sname} = dict[str, {val_type}]")

    lines.append("")

    # Sort schemas alphabetically for deterministic output. Enum names are left
    # out of the forward-reference set: the classes above are already defined,
    # and a quoted name in `"RecordingStatus" | str` fails when a functional
    # TypedDict evaluates it.
    schema_names = set(schemas) - enum_names
    generated_count = 0
    for name in sorted(schemas):
        schema = schemas[name]
        if schema.get("type") != "object" or not schema.get("properties"):
            continue

        required_fields = set(schema.get("required", []))
        props = schema["properties"]

        # A JSON key that is a Python keyword (e.g. `from` on Inbox::Forward) or
        # otherwise not a valid identifier cannot be a class-based TypedDict field
        # without mangling the key. Appending `_` (from_) would make the public
        # typing lie about the real wire key. When any key needs that, emit the
        # whole TypedDict with the functional TypedDict("Name", {...}) syntax,
        # which preserves the real JSON keys verbatim.
        needs_functional = any(
            (p in PYTHON_KEYWORDS) or (not p.isidentifier()) for p in props
        )

        lines.append("")
        if needs_functional:
            if schema.get("deprecated"):
                reason = escape_py_string(schema.get("x-deprecated-reason") or "deprecated")
                lines.append(f"# Deprecated: {reason}")
            lines.append(f'{name} = TypedDict("{name}", {{')
            for prop_name in sorted(props):
                prop = props[prop_name]
                is_optional = prop_name not in required_fields
                py_type = schema_to_type(prop, schemas, optional=is_optional)
                if prop.get("deprecated"):
                    reason = escape_py_string(prop.get("x-deprecated-reason") or "deprecated")
                    lines.append(f"    # deprecated (source-only): {reason}")
                # Forward-reference only the schema-name identifiers (types defined
                # later in the file), leaving NotRequired/list/Optional and builtins
                # bare so the functional TypedDict still SEES the NotRequired
                # qualifier at construction time — otherwise every field lands in
                # __required_keys__ and none in __optional_keys__, breaking runtime
                # introspection. E.g. NotRequired[TodoBucket] -> NotRequired["TodoBucket"].
                lines.append(f'    "{prop_name}": {quote_schema_refs(py_type, schema_names)},')
                if _wants_system_label(prop_name, prop, props):
                    lines.append('    "system_label": NotRequired[str],')
            lines.append("})")
            generated_count += 1
            continue

        lines.append(f"class {name}(TypedDict):")
        # Documentation-only deprecation (see #406): a real class docstring for a
        # wholly deprecated TypedDict. TypedDicts have no runtime docstring hook
        # for individual fields, so per-field deprecation is a source-only comment
        # below.
        if schema.get("deprecated"):
            reason = escape_py_string(schema.get("x-deprecated-reason") or "deprecated")
            lines.append(f'    """Deprecated: {reason}"""')

        for prop_name in sorted(props):
            prop = props[prop_name]
            is_optional = prop_name not in required_fields
            py_type = schema_to_type(prop, schemas, optional=is_optional)
            field_name = prop_name
            # TypedDict fields carry no directive; label deprecation honestly as a
            # source-only comment (see #406).
            if prop.get("deprecated"):
                # escape_py_string collapses control chars to escapes, so a
                # multi-line reason stays a single `#` comment line.
                reason = escape_py_string(prop.get("x-deprecated-reason") or "deprecated")
                lines.append(f"    # deprecated (source-only): {reason}")
            lines.append(f"    {field_name}: {py_type}")
            # Add system_label field after id for flexible integer fields
            # (system actors like LocalPerson have non-numeric labels as id)
            if _wants_system_label(prop_name, prop, props):
                lines.append("    system_label: NotRequired[str]")

        generated_count += 1

    # Deprecated former names (see deprecated_aliases), each a module-level alias
    # of its TypedDict. Emitted after every class so the target is already
    # defined. Documentation-only deprecation (see #406): a source comment, no
    # runtime or type-checker signal.
    for name, target in aliases:
        schema = schemas[name]
        reason = escape_py_string(schema.get("x-deprecated-reason") or "deprecated")
        lines.append("")
        lines.append(f"# Deprecated: {reason}")
        lines.append(f"{name} = {target}")

    if generated_count == 0:
        lines.append("")
        lines.append("# No object schemas found in spec")

    lines.append("")

    output = "\n".join(lines)

    output_path = Path(args.output)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(output, encoding="utf-8")
    print(f"Generated {output_path} ({generated_count} TypedDict classes)")


if __name__ == "__main__":
    main()
