"""Response guards shared by the merge-safe composites.

A merge-safe ``update``/``edit`` GETs a record, reads each writable field, and
PUTs the **full** representation back. The endpoint is full-replace, so every
value read here is written — including one the caller never mentioned. If the
read step coerces or forwards a malformed value instead of refusing it, that
value lands on the record.

There are two failure modes and they are the same defect wearing different
clothes:

* **erasure** — a falsey non-string coalesced to ``""`` by a plain ``or ""``
  (``False``, ``0``, ``[]``, ``{}`` all become ``""``), wiping the field;
* **corruption** — a truthy non-string forwarded verbatim (``42``, ``True``,
  ``["x"]``), writing a number, boolean, array or object where a string
  belongs.

Testing only the first is what let this class survive five review passes, so
both are refused here.

**The rule: a composite is safe exactly when a typed decoder sits between the
GET and the field read.** Go (``json.Unmarshal``), Swift (``Codable``) and
Kotlin (kotlinx.serialization) get one for free from their models. Python does
not — the generated services return ``dict[str, Any]``, so nothing rejects a
wrong-typed field and the check has to be explicit. That is why these guards
exist in Python, Ruby and TypeScript and nowhere else (#576).

Todolists carries its own copy of these guards (#574). #544 flattened the shape
those guards read - dropping the envelope-arm rung, not the guards - but did not
unify them here. A generated validating layer (#578) is the intended end state
for all of them.
"""

from __future__ import annotations

from typing import Any

from basecamp._person_id import Refusal, parse_int64
from basecamp._security import truncate as _truncate
from basecamp.errors import ApiError, UsageError
from basecamp.request_options import RequestOptions

# The wire's person id is an `int64`. Named here rather than imported, because
# `basecamp._person_id` keeps its own copies private to its scan.
_INT64_MIN = -(2**63)
_INT64_MAX = 2**63 - 1

_RESEND_HINT = (
    "The merge-safe update/edit resend this field verbatim, so a coerced or empty value "
    "would overwrite the current one. Use {escape} to write the record deliberately."
)


def describe(value: object) -> str:
    """Render a value for an error message without ever throwing.

    The guard's own error path must not fail while explaining a failure:
    ``repr`` is arbitrary user code and can raise. The type name is always
    available; the rendering is a bonus, capped per SPEC section 9 and dropped
    if it fails.
    """
    kind = type(value).__name__
    try:
        return f"{kind} {_truncate(repr(value))}"
    except Exception:
        return kind


def malformed(message: str, hint: str) -> ApiError:
    """Build the malformed-response error.

    ``ApiError``, not ``UsageError``: the value arrived in a successful API
    response, so nothing the caller passed is at fault. Non-retryable, because
    re-requesting cannot repair a malformed body.
    """
    return ApiError(_truncate(message), hint=hint, retryable=False)


def require_mapping(body: object, *, record: str, operation: str, escape: str) -> dict[str, Any]:
    """The response must be a JSON object before any field is read.

    One level up from the malformed-*field* guards: a successful GET can return
    a scalar, a list, or null. ``body.get(key)`` raises ``AttributeError`` on a
    scalar or ``None`` and is absent entirely on a list, so a malformed envelope
    would surface as a native ``TypeError``/``AttributeError`` instead of the
    documented statusless ``api_error``.
    """
    if not isinstance(body, dict):
        raise malformed(
            f"{operation} returned {describe(body)} where a {record.lower()} object was expected",
            "The merge-safe update/edit read this record's fields before rewriting them, so a "
            f"non-object body cannot be used. Use {escape} to write the record deliberately.",
        )
    return body


def writable_string(body: dict[str, Any], key: str, *, record: str, escape: str) -> str:
    """Read a writable string field, refusing to coerce a malformed one.

    An absent key or an explicit ``None`` is genuinely empty — there is nothing
    to preserve and ``""`` is what the server already holds. An actual string
    passes verbatim. Anything else is a malformed response and is refused
    **before** the PUT, naming the offending field.
    """
    value = body.get(key)
    if value is None:
        return ""
    if not isinstance(value, str):
        raise malformed(
            f"{record} field {key!r} is not a string: {describe(value)}",
            _RESEND_HINT.format(escape=escape),
        )
    return value


def required_writable_string(body: dict[str, Any], key: str, *, record: str, escape: str) -> str:
    """Read a writable string the record is *required* to carry.

    :func:`writable_string` treats an absent key or an explicit ``None`` as
    genuinely empty, which is right for an optional field — ``""`` is what the
    server already holds. It is wrong for a required one. Where the spec marks a
    response member ``@required`` and BC3 can never render it blank, an absent,
    null or blank value in a 2xx body is a **malformed response**, not an empty
    field. Coalescing it to ``""`` and sending that in the full-replace PUT
    would blank the real value on a call that never mentioned it — #576's defect
    exactly.

    Two records rely on this today and for the same reason: ``Document.title``
    is ``super.presence || "Untitled"`` and ``ScheduleEntry.summary`` is
    ``super.presence || "Untitled"``, so neither can come back blank from a
    healthy server.

    The wrong-type branch is delegated to :func:`writable_string`, so a required
    field and an optional one report a non-string identically.
    """
    value = body.get(key)
    if value is None or (isinstance(value, str) and not value.strip()):
        raise malformed(
            f'{record} field "{key}" is required but the response carried {describe(value)}',
            "The merge-safe update/edit resend this field verbatim, so a missing or blank value "
            f"would blank the current one. Use {escape} to write the record deliberately.",
        )
    return writable_string(body, key, record=record, escape=escape)


def required_writable_boolean(body: dict[str, Any], key: str, *, record: str, escape: str) -> bool:
    """Read a writable boolean the record is *required* to carry.

    The boolean analogue of :func:`required_writable_string`, and it cannot be
    expressed with a truthiness test: the value this guard most needs to admit
    is ``False``, which every ``or``/``if not`` idiom would treat as missing and
    replace with a default. ``ScheduleEntry.all_day`` is ``NOT NULL`` with a
    ``false`` default in BC3 and every partial emits it, so absent or null is a
    malformed response — and defaulting it to ``False`` would silently convert
    an all-day event into a midnight-to-midnight timed one on a call that only
    changed the summary.

    ``0``/``1`` are refused rather than coerced, for the same reason
    :func:`writable_string` refuses ``42``: JSON has a boolean type and the
    server uses it.
    """
    value = body.get(key)
    if value is None:
        raise malformed(
            f'{record} field "{key}" is required but the response carried {describe(value)}',
            "The merge-safe update/edit resend this field verbatim, so a missing value would "
            f"replace the current one with a default. Use {escape} to write the record deliberately.",
        )
    if not isinstance(value, bool):
        raise malformed(
            f"{record} field {key!r} is not a boolean: {describe(value)}",
            _RESEND_HINT.format(escape=escape),
        )
    return value


def writable_boolean(body: dict[str, Any], key: str, *, record: str, escape: str) -> bool:
    """Read an *optional* writable boolean, refusing to coerce a malformed one.

    :func:`writable_string`'s boolean sibling, and it stands in the same
    relation to :func:`required_writable_boolean` that ``writable_string`` does
    to ``required_writable_string``: an absent key or an explicit ``None`` is
    genuinely "not set" and returns ``False``, because that is what the server
    already holds.

    ``ScheduleEntry.highlighted`` is the case it exists for. The entry partial
    emits it unconditionally, but the reduced calendar partial behind
    ``GetUpcomingSchedule`` does not, and both render through the same schema —
    so the member is optional and absence is legitimate rather than malformed.

    What still cannot be tolerated is the *wrong type*: a ``"yes"`` or a ``1``
    must be refused, not coerced, because a caller who assigns the seeded value
    straight back sends whatever it was seeded with. That branch is delegated to
    :func:`required_writable_boolean`, so an optional boolean and a required one
    report a non-boolean identically.
    """
    if body.get(key) is None:
        return False
    return required_writable_boolean(body, key, record=record, escape=escape)


def _person_id_from_wire(value: object) -> int | None:
    """A PERSON's id as the reference reads one, or ``None`` when it could not.

    A person id is the one field in the generated model the reference decodes
    *flexibly* (``types.FlexibleInt64``, reached through ``Person.Id``), so it
    does not follow the rule the other id fields do:

    * an ``int`` in int64 range is itself — and one OUTSIDE that range is a
      decode failure there, so it is a refusal here;
    * ``bool`` is not an id, even though it is an ``int`` in Python;
    * a STRING is what ``ParseInt`` makes of it, sign included;
    * a string that refuses on SYNTAX is ``0`` and *not an error*, because that
      is the sentinel BC3 serves for system-generated entities (``"basecamp"``,
      ``"campfire"``) and the reference reads it as the system actor;
    * a string that refuses on RANGE fails the read;
    * anything else — a float, a list, a mapping, ``None`` — is a decode
      failure.

    The grammar is :func:`basecamp._person_id.parse_int64`, the same scan the
    pre-decode normalizer walks with, so the walk and this reader cannot drift:
    a person the walk reached and a person it did not must land on the same id,
    and until this called the shared scan they did not.

    ``None`` is a refusal and an ABSENT key is not, which is the one place the
    two part company: ``encoding/json`` calls the flexible decoder's own
    ``UnmarshalJSON`` for a JSON null, its number path leaves the buffer empty,
    and ``ParseInt("")`` fails — so ``{"id": null}`` fails the read while a
    missing ``"id"`` is the zero value with no error at all. The caller keeps
    them apart; an absent key never reaches this function.

    The message belongs to the field rather than to this reader, so a refusal is
    reported as ``None`` and the caller raises.
    """
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        # A direct range check, not `parse_int64(str(value))`. Routing it
        # through the scan would avoid naming the bounds twice, but `str` of an
        # `int` past 4300 digits raises a raw ValueError under Python's
        # default int-string limit — and, where a host has lifted that limit,
        # is quadratic. Python's arbitrary-precision `int` is the reason a check
        # is needed at all: the reference's decoder refuses a JSON number past
        # int64, and without this it would sail through into the PUT.
        return value if _INT64_MIN <= value <= _INT64_MAX else None
    if isinstance(value, str):
        parsed = parse_int64(value)
        if parsed is Refusal.SYNTAX:
            return 0
        if parsed is Refusal.RANGE:
            return None
        return parsed
    return None


def writable_id_list(body: dict[str, Any], key: str, *, record: str, escape: str) -> list[int]:
    """Read a list of person records and project it to their integer IDs.

    The analogue of :func:`writable_string` for the ID-list fields. The list
    comprehension it replaces (``[p["id"] for p in body.get(key) or []]``) has
    three ways to go wrong on malformed data: a non-list iterates as something
    else (a string yields characters, a dict yields its keys), a non-mapping
    element raises ``TypeError``, and a wrong-typed ``id`` rides through
    verbatim into the full-replace PUT — the same corruption as a wrong-typed
    string, one level down.

    What it must NOT do is refuse an id the reference accepts, which is the
    other half of the same defect and the one this guard had (#913). The
    reference reads each element through the generated ``Person``, whose ``Id``
    is the flexible decoder, and ``fieldsFromTodo`` appends what that produced
    with no filter of any kind — 0 included. So a string id, an absent id and a
    null ELEMENT are all values the reference writes back, and refusing them
    fails a call the reference completes.

    It must not lean on the pre-decode normalizer having reached the person
    first. Which people that walk finds is the walk's rule — the reference's own
    positional pass covers ``creator`` and ``participants`` and nothing else —
    and a person it did not find arrives here exactly as BC3 sent it. How often
    that is a string the fixtures cannot say: none of the person objects in
    ``spec/fixtures`` carries a string id. What they do show is that the marker
    the ``personable_type`` pass keys on is often missing — 3 of 7 ``assignees``
    people omit it.

    Per-element shapes and where each comes from:

    * a ``None`` element is ``0``. A JSON ``null`` in the array decodes to the
      reference's zero ``Person``, whose ``Id`` is 0 and is appended like any
      other.
    * a non-mapping element is a malformed response. The reference cannot
      unmarshal a number, string or boolean into a ``Person`` and fails the
      whole decode.
    * an ABSENT ``"id"`` is ``0`` (the zero value, no error), while a ``None``
      one is malformed — see :func:`_person_id_from_wire` for why those two
      differ here and nowhere else.
    """
    value = body.get(key)
    if value is None:
        return []
    if not isinstance(value, list):
        raise malformed(
            f"{record} field {key!r} is not an array: {describe(value)}",
            _RESEND_HINT.format(escape=escape),
        )
    ids: list[int] = []
    for index, element in enumerate(value):
        if element is None:
            ids.append(0)
            continue
        if not isinstance(element, dict):
            raise malformed(
                f"{record} field {key!r}[{index}] is not an object: {describe(element)}",
                _RESEND_HINT.format(escape=escape),
            )
        if "id" not in element:
            ids.append(0)
            continue
        person_id = _person_id_from_wire(element["id"])
        if person_id is None:
            raise malformed(
                f"{record} field {key!r}[{index}].id is not a person id: {describe(element['id'])}",
                _RESEND_HINT.format(escape=escape),
            )
        ids.append(person_id)
    return ids


def revalidating(options: RequestOptions | None) -> RequestOptions:
    """The options for the read a merge-safe composite makes before its write.

    SPEC section 18 rule 7: that read always goes to the origin. It carries the
    caller's headers, values and ``configure``, but sends
    ``Cache-Control: no-cache`` in place of any caller Cache-Control, so a cache
    beneath it (an HTTP cache under a transport, or an app executor's own)
    revalidates instead of handing back a stale body the write would put back
    over a concurrent change. The write itself keeps the caller's options.
    """
    if options is None:
        return RequestOptions(headers={"Cache-Control": "no-cache"})
    if not isinstance(options, RequestOptions):
        raise UsageError(f"request_options must be a RequestOptions, got {type(options).__name__}")
    headers = {name: value for name, value in options.headers.items() if name.lower() != "cache-control"}
    headers["Cache-Control"] = "no-cache"
    return RequestOptions(values=options.values, headers=headers, configure=options.configure)
