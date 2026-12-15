from __future__ import annotations

from collections.abc import Iterable
from urllib.parse import urljoin, urlparse, urlunparse

import httpx

from basecamp.errors import ApiError, UsageError

MAX_ERROR_MESSAGE_BYTES = 500
MAX_RESPONSE_BODY_BYTES = 50 * 1024 * 1024  # 50 MB
MAX_ERROR_BODY_BYTES = 1 * 1024 * 1024  # 1 MB

SENSITIVE_HEADERS = frozenset({"authorization", "cookie", "set-cookie", "x-csrf-token"})

# The Launchpad authorization endpoint lives on a different origin than the
# configured API base URL, so it is the one sanctioned destination for a
# credentialed cross-origin request. Any other foreign origin must be rejected.
LAUNCHPAD_AUTHORIZATION_URL = "https://launchpad.37signals.com/authorization.json"


def scrubbed_cause(exc: BaseException) -> BaseException:
    """The exception an SDK error may keep as its cause.

    An httpx error holds the request it failed on (``.request``), the
    Authorization header and body included, and an app that logs or reports
    the SDK's error (an error tracker walks ``__cause__``) would publish the
    credential. So an httpx error stands in by a fresh instance of its class
    with its message alone: no request, no traceback (whose frames hold the
    request in their locals) and no chain. The original is never changed.
    Anything else is kept as it is.
    """
    if isinstance(exc, httpx.HTTPError):
        stand_in = type(exc).__new__(type(exc))
        httpx.HTTPError.__init__(stand_in, str(exc))
        return stand_in
    return exc


def detached_response(response: httpx.Response) -> httpx.Response:
    """A response an SDK error may keep: the same response, cut from its requests.

    The error keeps the final response for DefaultExecutor, which reads its
    status, headers and body only. Its request carries the Authorization
    header, and so does the ``next_request`` httpx builds for a same-origin
    redirect it was told not to follow, and so does the transport's stream,
    which keeps the request it pooled the connection for. Called once the SDK
    has read the body and what it needs from the request. The response is cut
    rather than rebuilt: a new httpx.Response decodes its body again by its
    Content-Encoding, and this body is already decoded.
    """
    response.request = None  # type: ignore[assignment]
    response.next_request = None
    response.stream = httpx.ByteStream(response.content)
    return response


def truncate(s: str | None, max_bytes: int = MAX_ERROR_MESSAGE_BYTES) -> str:
    if s is None:
        return ""
    encoded = s.encode()
    if len(encoded) <= max_bytes:
        return s
    if max_bytes <= 3:
        return encoded[:max_bytes].decode(errors="ignore")
    return encoded[: max_bytes - 3].decode(errors="ignore") + "..."


def display_url(url: str) -> str:
    """Project a URL to origin+path for rendering (SPEC section 9).

    A download URL's query can carry a signed credential into hop 1, so hooks
    render origin and path only — no userinfo, query or fragment. The wire
    request keeps the full URL.
    """
    try:
        parsed = urlparse(url)
        port = parsed.port
    except ValueError:
        # No complete origin to project: the fixed token, never the input.
        return "unparsable"
    host = parsed.hostname or ""
    if not parsed.scheme or not host:
        return "unparsable"
    if ":" in host:
        host = f"[{host}]"
    netloc = f"{host}:{port}" if port is not None else host
    return urlunparse((parsed.scheme, netloc, parsed.path, "", "", ""))


def require_https(url: str, label: str = "URL") -> None:
    try:
        parsed = urlparse(url)
    except ValueError as e:
        raise UsageError(f"Invalid {label}: {url}") from e
    if parsed.scheme.lower() != "https":
        raise UsageError(f"{label} must use HTTPS: {url}")
    if not parsed.hostname:
        raise UsageError(f"{label} must include a hostname: {url}")


def _is_localhost_host(host: str) -> bool:
    h = host.lower()
    return h in ("localhost", "127.0.0.1", "::1") or h.endswith(".localhost")


def require_origin_root(raw: str, label: str = "origin") -> str:
    """Parse and enforce the origin-root profile, returning the normalized origin.

    Accepts iff scheme is https (or http on localhost), a host is present, any
    port is valid, the path is empty or exactly ``/``, and there is no query,
    fragment, or userinfo. Parsing uses ``httpx.URL`` — the SAME transport parser
    the client dials with, never a regex or a divergent parser like ``urllib`` —
    so bracketed IPv6 (``http://[::1]:3000``), ports, and IDNA/IPvFuture handling
    agree with the host the client actually dials (no parser-differential bypass).

    Raises :class:`~basecamp.errors.UsageError` on any violation: a bad
    caller-supplied origin is a usage error. Callers validating an *advertised*
    origin catch and reclassify (e.g. ``invalid_issuer_origin``).

    Returns the normalized origin (``scheme://host[:port]``, no trailing slash,
    default port dropped).
    """
    # Reject C0 controls, space, and backslash up front: URL parsers variously
    # strip tabs/newlines/surrounding spaces or percent-encode a space into the
    # host (httpx turns "https://host " into "https://host%20"), so a malformed
    # spelling could be cleaned and accepted. None is legitimate in an origin root.
    if any(c <= " " or c == "\\" for c in raw):
        raise UsageError(f"{label} contains invalid characters: {raw}")

    # Parse with httpx.URL — the SAME transport parser the client dials with (see
    # is_localhost below and _http.py) — so validation can never disagree with the
    # request about scheme/host/port. urllib and httpx diverge on IDNA labels and
    # IPvFuture authorities: validating with urllib let a malformed value pass here
    # yet be rewritten or rejected at request time (a parser differential). httpx
    # rejects an invalid IDNA A-label (IDNAError, a UnicodeError) and an IPvFuture
    # authority like "https://[v1.foo]" (InvalidURL) rather than converting them.
    try:
        url = httpx.URL(raw)
        scheme = url.scheme
        # Force IDNA validation: `.host` decodes the A-label and raises IDNAError
        # (a UnicodeError) on an invalid one (e.g. a trailing-hyphen label httpx
        # cannot represent), matching what the transport would reject at dial time.
        _ = url.host
        # Bind against the ASCII host the transport actually dials (raw_host is
        # the IDNA A-label form), NOT the decoded Unicode `.host`: an AS that
        # correctly echoes its ASCII issuer/resource URI must still match by
        # code-point. `.host` would rewrite "xn--..." to Unicode and break that.
        host = url.raw_host.decode("ascii")
    except (httpx.InvalidURL, ValueError) as exc:
        raise UsageError(f"Invalid {label}: not a valid absolute URL: {raw}") from exc

    if not scheme or not host:
        raise UsageError(f"Invalid {label}: not a valid absolute URL: {raw}")

    is_localhost_http = scheme == "http" and _is_localhost_host(host)
    if scheme != "https" and not is_localhost_http:
        raise UsageError(f"{label} must use HTTPS (or http on localhost): {raw}")
    # Reject on the *presence* of userinfo, not its truthiness: httpx drops an
    # empty userinfo (authorities like "@host" report userinfo == b""), so also
    # inspect the raw authority for an "@" delimiter regardless of what surrounds
    # it — an "@" there is always a userinfo delimiter (a host cannot contain one).
    authority = raw.split("://", 1)[-1].split("/", 1)[0].split("?", 1)[0].split("#", 1)[0]
    if url.userinfo or "@" in authority:
        raise UsageError(f"{label} must not contain userinfo: {raw}")
    # httpx collapses a bare trailing "?" to an empty query (b"") and a bare "#"
    # to an empty fragment (""), both falsy, so the parsed fields can't tell a
    # bare delimiter from none. Scan the raw input too: any "?"/"#" past the
    # scheme is a delimiter here (host/port carry neither; path is ""/"/" below).
    if url.query or url.fragment or "?" in raw or "#" in raw:
        raise UsageError(f"{label} must not contain a query or fragment: {raw}")
    if url.path not in ("", "/"):
        raise UsageError(f"{label} must be an origin root (no path): {raw}")
    # httpx resolves dot-segments ("/a/.." -> "/"), so url.path above misses a path
    # present in the raw input. Scan the raw path (from the first "/" after the
    # authority — "?"/"#" are already rejected above).
    after_authority = raw.split("://", 1)[1] if "://" in raw else raw
    slash = after_authority.find("/")
    if slash >= 0 and after_authority[slash:] != "/":
        raise UsageError(f"{label} must be an origin root (no path): {raw}")

    # A dangling port delimiter ("https://host:") normalizes to port None under
    # httpx, silently accepting a malformed authority. Also reject a signed port
    # token ("+1"/"-1"): httpx parses "+1" to 1, which would pass the range check.
    # Inspect the raw authority's port segment — IPv6 is bracketed ("[::1]"), so a
    # port follows "]:"; otherwise it follows the sole ":".
    if "]:" in authority:
        port_token: str | None = authority.rsplit("]:", 1)[1]
    elif "]" not in authority and ":" in authority:
        port_token = authority.rsplit(":", 1)[1]
    else:
        port_token = None
    if port_token is not None and not (port_token.isascii() and port_token.isdigit()):
        # Empty (dangling ":") or non-digit ("+1") port token — malformed authority.
        raise UsageError(f"{label} has an invalid port: {raw}")

    # httpx does not range-check the port (it accepts :99999), so enforce 1–65535
    # explicitly. httpx already drops an absent/default port to None.
    port = url.port
    if port is not None and not (1 <= port <= 65535):
        raise UsageError(f"{label} has an invalid port: {raw}")

    host_part = f"[{host}]" if ":" in host else host
    if port is None:
        return f"{scheme}://{host_part}"
    return f"{scheme}://{host_part}:{port}"


def is_localhost(url: str) -> bool:
    # Decide with the SAME parser the transport dials with (httpx.URL, see
    # _http.py) so the guard can never disagree with the client about which
    # host a URL targets. A guard that extracts the host with a different
    # parser than the transport invites parser-differential bypasses.
    try:
        parsed = httpx.URL(url)
        host = parsed.host.lower()
    except (httpx.InvalidURL, ValueError):
        # ValueError: httpx raises idna's IDNAError (a UnicodeError) on an
        # invalid A-label rather than InvalidURL.
        return False
    # The carve-out is limited to HTTP(S) so credential guards fail closed on
    # any other scheme (e.g. ws://localhost).
    if parsed.scheme.lower() not in ("http", "https"):
        return False
    return host in ("localhost", "127.0.0.1", "::1") or host.endswith(".localhost")


def development_http_host_entries(hosts: object) -> list[object]:
    """The entries of a development-hosts collection, or UsageError for its shape.

    A single string is refused rather than read as its characters. The entries
    themselves are not checked here: :func:`check_development_http_host` does that.
    """
    if isinstance(hosts, (str, bytes)):
        raise UsageError("development_http_hosts must be a collection of host names, not a single string")
    try:
        return list(hosts)  # type: ignore[call-overload]
    except TypeError as e:
        raise UsageError("development_http_hosts must be an iterable of host names") from e


def check_development_http_host(entry: object) -> tuple[str, None] | tuple[None, str]:
    """One development HTTP host entry: ``(host, None)`` when accepted, ``(None, reason)`` when refused.

    The one rule for an entry (SPEC section 9 "Development Hosts"): a bare
    host, with no scheme, port, path, query, fragment, userinfo or wildcard,
    and not empty. The accepted host is the form :func:`is_development_host`
    compares against: the ASCII host ``httpx.URL`` (the transport's parser)
    dials for ``http://<entry>/`` (the IDNA A-label for a Unicode name),
    lowercased. :meth:`basecamp.Config.development_http_host_refusal` and the
    Config constructor both read this.
    """
    if not isinstance(entry, str):
        return None, "must be a string"
    if not entry:
        return None, "must not be empty"
    if any(c <= " " or c in "\\/:@?#*%[]" for c in entry):
        return None, "must be a bare host (no scheme, port, path, userinfo or wildcard)"
    try:
        host = _dialed_host(httpx.URL(f"http://{entry}/"))
    except (httpx.InvalidURL, ValueError):
        return None, "is not a valid host"
    if not host:
        return None, "is not a valid host"
    return host, None


def normalize_development_http_hosts(hosts: object) -> frozenset[str]:
    """Validate a client's development HTTP hosts and return them lowercased.

    Each entry is checked by :func:`check_development_http_host` and stored in
    the form it returns.

    Raises :class:`~basecamp.errors.UsageError` on any malformed entry.
    """
    normalized: set[str] = set()
    for entry in development_http_host_entries(hosts):
        host, reason = check_development_http_host(entry)
        if host is None:
            shown = truncate(entry) if isinstance(entry, str) else repr(entry)
            raise UsageError(f"development_http_hosts entry {reason}" + (f": {shown}" if shown else ""))
        normalized.add(host)
    return frozenset(normalized)


def is_development_host(url: str, hosts: Iterable[str]) -> bool:
    """True iff ``url`` is http(s) and its host is one of ``hosts``, exactly.

    ``hosts`` is a set :func:`normalize_development_http_hosts` returned. The
    host is read with the transport's parser (httpx.URL), as is_localhost does,
    so ``http://listed.test@evil.test/`` reads as evil.test and does not match.
    """
    if not hosts:
        return False
    try:
        parsed = httpx.URL(url)
        host = _dialed_host(parsed)
    except (httpx.InvalidURL, ValueError):
        return False
    if parsed.scheme.lower() not in ("http", "https"):
        return False
    return bool(host) and host in hosts


def _dialed_host(parsed: httpx.URL) -> str:
    # The ASCII host the transport dials (raw_host is the IDNA A-label form),
    # lowercased; .host is touched first so an invalid A-label raises here as
    # it would at dial time.
    _ = parsed.host
    return parsed.raw_host.decode("ascii").lower()


def permits_cleartext(url: str, development_hosts: Iterable[str] = frozenset()) -> bool:
    """True iff ``url`` may use plain http: a localhost URL or a listed development host.

    The scheme exemption only. A listed host gets no origin waiver: where
    localhost is let past a same-origin check, a development host still has to
    be same-origin with the base URL (SPEC section 9 "Development Hosts").
    """
    return is_localhost(url) or is_development_host(url, development_hosts)


def same_origin(a: str, b: str) -> bool:
    # Same parser as the transport (httpx.URL) — see is_localhost.
    try:
        ua = httpx.URL(a)
        ub = httpx.URL(b)
        if not ua.scheme or not ub.scheme:
            return False
        # A URL carrying userinfo is not the configured origin: httpx turns it
        # into Basic auth that replaces the bearer token on the request.
        if ua.userinfo or ub.userinfo:
            return False
        return ua.scheme.lower() == ub.scheme.lower() and _normalize_host(ua) == _normalize_host(ub)
    except (httpx.InvalidURL, ValueError):
        # ValueError: an invalid IDNA A-label raises idna's IDNAError (a
        # UnicodeError), not InvalidURL, at parse time or when .host decodes it.
        return False


def resolve_url(base: str, target: str) -> str:
    try:
        return urljoin(base, target)
    except ValueError:
        return target


def check_body_size(
    body: bytes | str | None, max_bytes: int = MAX_RESPONSE_BODY_BYTES, label: str = "Response"
) -> None:
    if body is None:
        return
    size = len(body) if isinstance(body, bytes) else len(body.encode())
    if size > max_bytes:
        raise ApiError(f"{label} body too large ({size} bytes, max {max_bytes})")


def redact_headers(headers: dict[str, str]) -> dict[str, str]:
    return {k: "[REDACTED]" if k.lower() in SENSITIVE_HEADERS else v for k, v in headers.items()}


def _normalize_host(parsed: httpx.URL) -> str:
    host = parsed.host.lower()
    # httpx already drops an explicit default port (:443/:80) at parse time;
    # keep the normalization anyway so this cannot silently regress.
    port = parsed.port
    if port is None:
        return host
    if parsed.scheme.lower() == "https" and port == 443:
        return host
    if parsed.scheme.lower() == "http" and port == 80:
        return host
    # Bracket an IPv6 host, so "[::1]:8080" never reads as the host
    # "::1:8080" on the default port.
    host_part = f"[{host}]" if ":" in host else host
    return f"{host_part}:{port}"
