"""URL resolution (SPEC.md section 25).

:meth:`AccountClient.resolve_url <basecamp.AccountClient.resolve_url>` answers one
question about a Basecamp URL from outside the program (a tapped deep link, a
push notification's target, an ``app_url``): which modeled read does it
address? It is offline and never guesses. The paths it knows come from the
generated route table (``basecamp.generated.resource_routes``, emitted from the
spec's ``@basecampResourceRoute`` traits); this module is only the matching
algorithm. It sends nothing, reads nothing and calls no hook.
"""

from __future__ import annotations

import datetime
from collections.abc import Iterable, Mapping
from dataclasses import dataclass, field
from types import MappingProxyType
from typing import ClassVar, Literal

from basecamp import _security
from basecamp.errors import UsageError
from basecamp.generated.resource_routes import RESOURCE_ORIGIN_FAMILIES, RESOURCE_ROUTES, ResourceKind

__all__ = [
    "ResolvedForeign",
    "ResolvedInvalid",
    "ResolvedOtherAccount",
    "ResolvedResource",
    "ResolvedUnrecognized",
    "ResolvedUrl",
    "ResourceKind",
    "ResourceRef",
]

# 2^53 - 1, the largest id every SDK's generated reads take without rounding
# (SPEC.md section 25 "Result").
MAX_RESOLVED_ID = 2**53 - 1


@dataclass(frozen=True, slots=True)
class ResourceRef:
    """A modeled read and the ids it takes.

    It is the address the URL spells, not a promise that the record exists:
    the read finds out. Read it with the generated method ``operation`` names,
    passing ``kwargs``: ``account.todos.get(**ref.kwargs)`` for ``GetTodo``.
    """

    kind: ResourceKind
    #: The generated operation id, e.g. ``"GetTodo"``.
    operation: str
    #: The project the URL is scoped by (``{bucketId}``); None when the URL names
    #: none. A Project's own id is its ``projectId`` param.
    bucket_id: int | None
    #: The operation's path labels other than accountId, in the operation's
    #: order, named as the spec names them (``todoId``): an int id, or for
    #: GetScheduleEntryOccurrence's ``date`` a ``YYYY-MM-DD`` string.
    params: Mapping[str, int | str] = field(hash=False)
    #: The recording the page was opened scrolled to (``#__recording_<id>``): an
    #: unverified focus id of unknown kind, which GetRecording reads. None when
    #: the URL has none.
    anchor: int | None = None
    #: True when the URL carried a non-empty query and the read is one a query
    #: may filter or page (an account page or a listing): the reference names
    #: the read unfiltered, so a caller that cannot apply the query itself
    #: should open the URL instead (SPEC.md section 25 "Unapplied queries").
    #: The query itself is not carried.
    has_unapplied_query: bool = False

    def __hash__(self) -> int:
        # params is a read-only mapping, so it can't be hashed as a field; hash
        # its items so refs differing only by id don't all collide.
        return hash(
            (
                self.kind,
                self.operation,
                self.bucket_id,
                frozenset(self.params.items()),
                self.anchor,
                self.has_unapplied_query,
            )
        )

    @property
    def kwargs(self) -> dict[str, int | str]:
        """``params`` keyed by the generated Python method's keyword names (``todo_id``)."""
        keywords = _KEYWORDS[self.kind]
        return {keywords[name]: value for name, value in self.params.items()}


@dataclass(frozen=True, slots=True)
class ResolvedResource:
    """The URL addresses a modeled read; ``resource`` names it."""

    outcome: ClassVar[Literal["resource"]] = "resource"

    #: The account the path names, as bc3 writes it in a path: its decimal id,
    #: zero-padded to seven digits.
    account_id: str
    resource: ResourceRef


@dataclass(frozen=True, slots=True)
class ResolvedOtherAccount:
    """An address in an account other than this client's; route it to that account's client."""

    outcome: ClassVar[Literal["other_account"]] = "other_account"

    #: The other account's id, zero-padded to seven digits as bc3 writes it.
    account_id: str


@dataclass(frozen=True, slots=True)
class ResolvedUnrecognized:
    """This client's Basecamp, but no modeled read; open it in a web view."""

    outcome: ClassVar[Literal["unrecognized"]] = "unrecognized"

    #: This client's account id when the path named it, else None.
    account_id: str | None = None


@dataclass(frozen=True, slots=True)
class ResolvedForeign:
    """Not one of this client's Basecamp origins."""

    outcome: ClassVar[Literal["foreign"]] = "foreign"

    @property
    def account_id(self) -> None:
        """Always None: no account is read from a foreign URL."""
        return None


@dataclass(frozen=True, slots=True)
class ResolvedInvalid:
    """Not a URL the resolver will read."""

    outcome: ClassVar[Literal["invalid"]] = "invalid"

    @property
    def account_id(self) -> None:
        """Always None: no account is read from an invalid URL."""
        return None


ResolvedUrl = ResolvedResource | ResolvedOtherAccount | ResolvedUnrecognized | ResolvedForeign | ResolvedInvalid

_KEYWORDS: dict[ResourceKind, dict[str, str]] = {
    kind: {name: keyword for name, keyword, _ in labels} for kind, _, labels, _, _ in RESOURCE_ROUTES
}

_Origin = tuple[str, str, int]

_DEFAULT_PORTS = {"https": 443, "http": 80}
_HEX = frozenset("0123456789abcdefABCDEF")
_LDH = frozenset("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-")


def resolve_url(
    raw_url: str,
    *,
    base_url: str,
    account_id: str,
    origins: Iterable[str] | None = None,
    development_hosts: Iterable[str] = frozenset(),
    web_origins: Iterable[str] = (),
) -> ResolvedUrl:
    """SPEC.md section 25 resolveUrl. The account clients' ``resolve_url`` call this.

    Raises :class:`~basecamp.errors.UsageError` only for a malformed ``origins``
    entry; every outcome for ``raw_url`` is a value.
    """
    accepted = accepted_origins(base_url, web_origins, development_hosts)
    if origins is not None:
        if isinstance(origins, (str, bytes)) or not isinstance(origins, Iterable):
            raise UsageError("resolve_url origins must be a collection of origin strings")
        for raw in origins:
            accepted.add(_exact_origin(raw, development_hosts, "resolver origin refused"))
    if not isinstance(raw_url, str):
        return ResolvedInvalid()
    return _resolve(raw_url, accepted, account_id)


def accepted_origins(base_url: str, web_origins: Iterable[str], development_hosts: Iterable[str]) -> set[_Origin]:
    """SPEC.md section 25 acceptedOrigins: the base URL's origin, its origin family and the client's web origins.

    Section 24's links are checked against the same set.
    """
    accepted = {_exact_origin(raw, development_hosts, "web origin refused") for raw in web_origins}
    base = _base_origin(base_url)
    if base is not None:
        accepted.add(base)
        for family in RESOURCE_ORIGIN_FAMILIES:
            members = [_base_origin(m) for m in family]
            if base in members:
                accepted.update(m for m in members if m is not None)
    return accepted


def web_origin_entries(origins: object) -> tuple[object, ...]:
    """The ``web_origins`` setting as a tuple, or ``UsageError`` for its shape.

    The entries themselves are not checked here: :func:`web_origin_refusal_reason` does that.
    """
    if isinstance(origins, (str, bytes)) or not isinstance(origins, Iterable):
        raise UsageError("web_origins must be a collection of origin strings")
    return tuple(origins)


def web_origin_refusal_reason(raw: object, development_hosts: Iterable[str]) -> str | None:
    """Why one listed origin is refused (section 25 acceptedOrigins step 3), or None when accepted.

    ``development_hosts`` is a set :func:`basecamp._security.normalize_development_http_hosts`
    returned, or one built the same way.
    """
    if not isinstance(raw, str):
        return "it is not a string"
    split = _split_authority(raw)
    if split is None or split[3] not in ("", "/") or _has_forbidden_char(raw):
        return "it is not a scheme and authority with no path"
    if split[0] != "https" and not _security.permits_cleartext(raw, development_hosts):
        return "plain http is allowed only for localhost and development hosts"
    return None


def origin_of(url: str) -> _Origin | None:
    """A URL's origin, read from the string as written, or None when it has none."""
    split = _split_authority(url)
    return _origin_key(split[0], split[1], split[2]) if split else None


def _exact_origin(raw: object, development_hosts: Iterable[str], refused: str) -> _Origin:
    # Section 25 acceptedOrigins step 3: one listed origin.
    reason = web_origin_refusal_reason(raw, development_hosts)
    split = _split_authority(raw) if isinstance(raw, str) else None
    if reason is not None or split is None:
        raise UsageError(f"{refused}: {reason}")
    scheme, host, port, _ = split
    return _origin_key(scheme, host, port)


def _base_origin(url: str) -> _Origin | None:
    # SPEC.md section 25 "Which configuration it reads": the authority with any
    # userinfo dropped through the last "@", the host by step 1b as written,
    # and the port as a decimal number of any width. A step-1a character in the
    # authority, a host outside the grammar or a port out of range gives no
    # origin. The path is not read.
    lower = url[:8].lower()
    scheme = "https://" if lower.startswith("https://") else "http://" if lower.startswith("http://") else None
    if scheme is None:
        return None
    rest = url[len(scheme) :]
    cut = min((i for i in (rest.find("/"), rest.find("?"), rest.find("#")) if i >= 0), default=len(rest))
    authority = rest[:cut]
    if _has_forbidden_char(authority):
        return None
    authority = authority.rpartition("@")[2]
    host, sep, digits = authority.partition(":")
    if sep:
        if not _all_digits(digits):
            return None
        authority = f"{host}:{digits.lstrip('0')}"
    return origin_of(scheme + authority)


def _origin_key(scheme: str, host: str, port: str) -> _Origin:
    return (scheme, host.lower(), int(port) if port else _DEFAULT_PORTS[scheme])


def _has_forbidden_char(s: str) -> bool:
    return any(c <= " " or c >= "\x7f" or c == "\\" for c in s)


def _split_authority(s: str) -> tuple[str, str, str, str] | None:
    """Step 1b: (scheme, host, port, rest) of a string as written, or None."""
    lower = s[:8].lower()
    if lower.startswith("https://"):
        scheme, rest = "https", s[8:]
    elif lower.startswith("http://"):
        scheme, rest = "http", s[7:]
    else:
        return None
    cut = min((i for i in (rest.find("/"), rest.find("?"), rest.find("#")) if i >= 0), default=len(rest))
    authority, rest = rest[:cut], rest[cut:]
    host, sep, port = authority.partition(":")
    if sep and not _valid_port(port):
        return None
    if not _valid_host(host):
        return None
    return scheme, host, port, rest


def _valid_port(p: str) -> bool:
    return 1 <= len(p) <= 5 and _all_digits(p) and 1 <= int(p) <= 65535


def _valid_host(h: str) -> bool:
    if not h:
        return False
    return all(
        label and label[0] != "-" and label[-1] != "-" and all(c in _LDH for c in label) for label in h.split(".")
    )


def _all_digits(s: str) -> bool:
    return s.isascii() and s.isdigit()


def _resolve(raw: str, accepted: set[_Origin], account_id: str) -> ResolvedUrl:
    """Steps 1 to 8."""
    # Step 1.
    if _has_forbidden_char(raw):
        return ResolvedInvalid()
    split = _split_authority(raw)
    if split is None:
        return ResolvedInvalid()
    scheme, host, port, rest = split
    path, _, fragment = rest.partition("#")
    path, _, query = path.partition("?")
    for i, c in enumerate(path):
        if c == "%" and (i + 2 >= len(path) or path[i + 1] not in _HEX or path[i + 2] not in _HEX):
            return ResolvedInvalid()

    # Step 2.
    if _origin_key(scheme, host, port) not in accepted:
        return ResolvedForeign()

    # Step 3.
    if path in ("", "/"):
        return ResolvedUnrecognized()
    path = path.removesuffix("/")
    segments = path[1:].split("/")
    for seg in segments:
        lower = seg.lower()
        if seg == "" or lower.replace("%2e", ".") in (".", "..") or "%2f" in lower or "%5c" in lower:
            return ResolvedInvalid()

    # Step 4.
    slug = segments[0]
    if len(slug) < 7 or not _all_digits(slug):
        return ResolvedUnrecognized()
    account = slug.lstrip("0")
    if not account:
        return ResolvedUnrecognized()
    # A configured id that is not a decimal number equals no slug.
    same = _all_digits(account_id) and account == account_id.lstrip("0")
    # The id as bc3 writes it in a path, padded to seven digits (AccountSlug's
    # "%07d"), so a client built from it addresses the same account.
    account = account.rjust(7, "0")
    if not same:
        return ResolvedOtherAccount(account_id=account)

    # Step 5.
    rest_segments = segments[1:]
    has_json = bool(rest_segments) and rest_segments[-1].endswith(".json")
    if has_json:
        rest_segments = [*rest_segments[:-1], rest_segments[-1].removesuffix(".json")]

    # Step 6. The table is unambiguous, so at most one path matches.
    for kind, operation, labels, paths, query_filters in RESOURCE_ROUTES:
        for pattern in paths:
            values = _match(pattern, rest_segments, has_json, labels)
            if values is None:
                continue
            bucket = values.get("bucketId")
            return ResolvedResource(
                account_id=account,
                resource=ResourceRef(
                    kind=kind,
                    operation=operation,
                    bucket_id=bucket if isinstance(bucket, int) else None,
                    params=MappingProxyType({name: values[name] for name, _, _ in labels}),
                    anchor=_anchor(fragment),
                    # Step 8. The query is never applied; say so where it may
                    # have filtered the read.
                    has_unapplied_query=query_filters and query != "",
                ),
            )
    return ResolvedUnrecognized(account_id=account)


def _anchor(fragment: str) -> int | None:
    """Step 7.

    A fragment directive (``:~:text=...``) is not part of the anchor; browsers
    append it and strip it again.
    """
    focus = fragment.partition(":~:")[0]
    if not focus.startswith("__recording_"):
        return None
    return _parse_id(focus[len("__recording_") :])


def _match(
    pattern: str, segments: list[str], has_json: bool, labels: tuple[tuple[str, str, bool], ...]
) -> dict[str, int | str] | None:
    """Step 6 for one table path: each label's value by name, or None."""
    parts = pattern.split("/")
    if len(parts) != len(segments) or (has_json and "@" in pattern):
        return None
    is_date = {name: date for name, _, date in labels}
    values: dict[str, int | str] = {}

    def bind(label: str, seg: str) -> bool:
        name = label[1:-1]
        value: int | str | None = _parse_date(seg) if is_date.get(name) else _parse_id(seg)
        if value is None:
            return False
        values[name] = value
        return True

    for part, seg in zip(parts, segments, strict=True):
        if not part.startswith("{"):
            if part != seg:
                return None
        elif "@" in part:
            left, _, right = part.partition("@")
            if seg.count("@") != 1:
                return None
            a, _, b = seg.partition("@")
            if not (bind(left, a) and bind(right, b)):
                return None
        elif not bind(part, seg):
            return None
    return values


def _parse_id(s: str) -> int | None:
    """An integer label: ASCII digits, no leading zero, 1 to 2^53 - 1."""
    if not s or len(s) > 16 or s[0] == "0" or not _all_digits(s):
        return None
    n = int(s)
    return n if n <= MAX_RESOLVED_ID else None


def _parse_date(s: str) -> str | None:
    """The date label: YYYYMMDD or YYYY-MM-DD naming a real date, years 0001 to 9999."""
    if len(s) == 8 and _all_digits(s):
        y, m, d = s[0:4], s[4:6], s[6:8]
    elif len(s) == 10 and s[4] == "-" and s[7] == "-" and _all_digits(s[0:4] + s[5:7] + s[8:10]):
        y, m, d = s[0:4], s[5:7], s[8:10]
    else:
        return None
    try:
        return datetime.date(int(y), int(m), int(d)).isoformat()
    except ValueError:
        return None
