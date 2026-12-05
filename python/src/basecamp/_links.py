"""Server-provided link validation (SPEC section 24, Link Validation).

A link is a URL the server handed out for acting on a resource (a recording's
``bookmark_url``, a notification's ``unread_url``). A link sibling sends its
operation's method to that URL verbatim, so before anything is sent the URL is
held to the client it is about to be sent with: an absolute URL, on the
configured origin (or Basecamp's own app host for that origin, rewritten onto
it), in the client's account, ending with the path every link of its kind ends
with. Every refusal is a :class:`~basecamp.errors.UsageError` raised before any
request and before the operation's hooks.

Parsing is ``httpx.URL``, the parser the transport dials with; the path
checks read the path as written, because httpx resolves literal dot segments
while parsing and would hide the ``/999/../1234/...`` that step 4 refuses.
"""

from __future__ import annotations

import re

import httpx

from basecamp import _security
from basecamp.errors import UsageError

# ``<label>.basecampapi.com`` — one DNS label, so ``a.b.basecampapi.com`` has no app origin.
_API_HOST = re.compile(r"^([a-z0-9-]+)\.basecampapi\.com$")

_JSON = ".json"


def app_origin(base_url: str) -> str | None:
    """The app origin Basecamp writes links on for ``base_url``, or None.

    ``https://<label>.basecampapi.com`` has ``https://<label>.basecamp.com``;
    any other base URL (a localhost server, a proxy) has none.
    """
    try:
        host = httpx.URL(base_url).host.lower()
    except (httpx.InvalidURL, TypeError, ValueError):
        return None
    match = _API_HOST.match(host)
    return f"https://{match.group(1)}.basecamp.com" if match else None


# A character no link bc3 writes holds and parsers disagree on: every control and
# space (U+0000-U+0020), DEL, and anything outside ASCII (SPEC section 24 step 1).
_UNSAFE_CHAR = re.compile(r"[\x00-\x20\x7f-\U0010ffff]")
_BAD_ESCAPE = re.compile(r"%(?![0-9A-Fa-f]{2})")
# The as-written parts of an absolute URL: `scheme://authority` then the path.
_WRITTEN = re.compile(r"^[A-Za-z][A-Za-z0-9+.-]*://(?P<authority>[^/?#]*)(?P<path>[^?#]*)")
# Userinfo as written, for keeping it out of a refusal's message.
_WRITTEN_USERINFO = re.compile(r"^((?:[A-Za-z][A-Za-z0-9+.-]*:)?(?:[/\\]{2})?)[^/?#\\]*@")
# A segment a server may normalise into another one: dot segments in any case or
# encoding, and a backslash, literal or `%5C` (SPEC section 24 step 4): httpx sends
# it raw, and WHATWG-style parsers read it as `/`.
_DOT = re.compile(r"^(\.|%2e){1,2}$", re.IGNORECASE)
_ENCODED_BACKSLASH = re.compile(r"%5c", re.IGNORECASE)
# An encoded `/` stays only inside a final `*` segment (step 6): a readable's sgid
# is standard Base64, and Rails writes its `/` as `%2F` inside that one segment;
# httpx sends the escape unchanged.
_ENCODED_SLASH = re.compile(r"%2f", re.IGNORECASE)


def _shown(link: object) -> str:
    """The link for a refusal's message: origin and path at most (SPEC section 9).

    Userinfo, a query and a fragment are cut from the string as written, before
    anything parses it, so a link no parser accepts cannot leak them either.
    """
    if not isinstance(link, str):
        return f"of type {type(link).__name__}"
    origin_and_path = re.split(r"[?#]", link, maxsplit=1)[0]
    return _security.truncate(ascii(_WRITTEN_USERINFO.sub(r"\1", origin_and_path)))


def _refuse(kind: str, link: object, reason: str) -> UsageError:
    return UsageError(f"Refusing {kind} link {_shown(link)}: {reason}")


def _port_token(authority: str) -> str | None:
    """The port as written in a userinfo-free authority, or None when none is written."""
    if authority.startswith("["):
        _, bracket, after = authority.partition("]")
        return after[1:] if bracket and after.startswith(":") else None
    return authority.rsplit(":", 1)[1] if ":" in authority else None


def _wildcard_matches(segment: str) -> bool:
    # `*` is exactly one segment, never an empty one or one that is only the extension.
    return segment not in ("", _JSON)


def path_matches_suffix(segments: list[str], path_suffix: str) -> bool:
    """Whether ``segments`` (the path after the account segment) end with ``path_suffix``.

    The last segment matches with or without one ``.json`` extension, judged
    after removing it. ``*`` matches one segment that is then neither empty nor
    ``.json``. An encoded slash (``%2F``) may appear only inside a ``*`` that is
    the suffix's last segment, and even there no part between encoded slashes
    may be empty, ``.`` or ``..``.
    """
    pattern = path_suffix.split("/")
    if not segments or len(segments) < len(pattern):
        return False
    final_wildcard = pattern[-1] == "*"
    for i, segment in enumerate(segments):
        if _ENCODED_SLASH.search(segment) and not (final_wildcard and i == len(segments) - 1):
            return False
    last = segments[-1]
    stem = last[: -len(_JSON)] if last.endswith(_JSON) else last
    tail = [*segments[len(segments) - len(pattern) : -1], stem]
    for segment, expected in zip(tail, pattern, strict=True):
        if not (_wildcard_matches(segment) if expected == "*" else segment == expected):
            return False
    if final_wildcard:
        parts = _ENCODED_SLASH.split(stem)
        if len(parts) > 1 and any(not part or _DOT.match(part) for part in parts):
            return False
    return True


def validate_link(link: object, *, kind: str, path_suffix: str, base_url: str, account_id: str) -> str:
    """Return the URL to send for ``link``, or raise ``UsageError`` (SPEC section 24, Link Validation).

    1. As written, it may hold no control, space, DEL or non-ASCII character,
       no backslash before the path, and no ``%`` without two hex digits. It
       must parse as an absolute URL (scheme and host) whose port, if written,
       is plain digits, with no userinfo, query or fragment.
    2. A link on the app origin of ``base_url`` (see :func:`app_origin`) is
       moved onto ``base_url``'s origin, path kept.
    3. It must then share ``base_url``'s origin.
    4. Its path as written, split on ``/``, may hold no empty segment, no dot
       segment in any case or encoding, and no backslash, literal or ``%5C``.
    5. Its first segment must be ``account_id``.
    6. The segments after it must end with ``path_suffix`` (see
       :func:`path_matches_suffix`).

    The returned URL is ``base_url``'s origin with the link's path as written.
    A refusal's message shows the link's origin and path at most.
    """
    if not isinstance(link, str) or not link:
        raise _refuse(kind, link, "a link must be a non-empty string")
    if _UNSAFE_CHAR.search(link):
        raise _refuse(kind, link, "it holds a space, a control or a non-ASCII character")
    scheme_end = link.find("://")
    authority_start = scheme_end + 3 if scheme_end >= 0 else 0
    path_start = link.find("/", authority_start)
    if "\\" in link[: path_start if path_start >= 0 else len(link)]:
        raise _refuse(kind, link, "it holds a backslash before the path")
    if _BAD_ESCAPE.search(link):
        raise _refuse(kind, link, "it holds a % not followed by two hex digits")
    # Read off the string, not the parsed URL: httpx drops an empty `?`, `#` or `@`.
    written = _WRITTEN.match(link)
    if written is not None and "@" in written.group("authority"):
        raise _refuse(kind, link, "it carries userinfo")
    if "?" in link:
        raise _refuse(kind, link, "it carries a query")
    if "#" in link:
        raise _refuse(kind, link, "it carries a fragment")
    url: httpx.URL | None
    try:
        url = httpx.URL(link)
        url.host  # noqa: B018 - a malformed authority raises on access
    except (httpx.InvalidURL, TypeError, ValueError):
        url = None  # raised below, outside this handler, so no parser message rides along
    if url is None:
        raise _refuse(kind, link, "it does not parse as a URL")
    if written is None or not url.scheme or not url.host:
        raise _refuse(kind, link, "it is not an absolute URL")
    if url.userinfo:
        raise _refuse(kind, link, "it carries userinfo")
    port = _port_token(written.group("authority"))
    if port is not None and not (port.isascii() and port.isdigit()):
        raise _refuse(kind, link, "its port is not plain decimal digits")

    origin = str(url)
    app = app_origin(base_url)
    if app is not None and _security.same_origin(origin, app):
        origin = base_url
    if not _security.same_origin(origin, base_url):
        raise _refuse(kind, link, "it is not on the configured base URL's origin")

    # As written: httpx resolves literal dot segments while parsing, which would
    # hide exactly what this step refuses.
    path = written.group("path")
    segments = path.split("/")[1:] if path.startswith("/") else []
    for segment in segments:
        if not segment:
            raise _refuse(kind, link, "its path holds an empty segment")
        if _DOT.match(segment):
            raise _refuse(kind, link, "its path holds a dot segment")
        if "\\" in segment or _ENCODED_BACKSLASH.search(segment):
            raise _refuse(kind, link, "its path holds a backslash")
    if not segments or segments[0] != str(account_id):
        raise _refuse(kind, link, f"it is not for this client's account {account_id}")
    if not path_matches_suffix(segments[1:], path_suffix):
        raise _refuse(kind, link, f"its path does not end with {path_suffix}")

    return str(httpx.URL(base_url).copy_with(raw_path=path.encode("ascii")))
