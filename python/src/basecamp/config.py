from __future__ import annotations

import math
import os
from collections.abc import Iterable
from dataclasses import dataclass
from typing import Any

from basecamp import _security
from basecamp.errors import UsageError
from basecamp.resolve import web_origin_entries, web_origin_refusal_reason

DEFAULT_BASE_URL = "https://3.basecampapi.com"
DEFAULT_TIMEOUT = 30.0
DEFAULT_MAX_RETRIES = 3
DEFAULT_BASE_DELAY = 1.0
DEFAULT_MAX_JITTER = 0.1
DEFAULT_MAX_PAGES = 10_000

# Ceiling on the backoff term (SPEC section 7, "Backoff Ceiling"), in seconds.
# Jitter is added after the clamp, so the longest single backoff sleep is this
# plus max_jitter.
MAX_BACKOFF_DELAY = 30.0


def _saturating_exponent(base_delay: float) -> int:
    """Smallest exponent ``e`` with ``base_delay * 2**e >= MAX_BACKOFF_DELAY``.

    Derived from the *configured* base rather than assumed. A fixed exponent cap
    plus a trailing ``min(..., MAX_BACKOFF_DELAY)`` looks equivalent and is not:
    for a small enough base the capped product never reaches the ceiling, so the
    delay plateaus below it forever. At ``base_delay=1e-30`` a cap of 64 pins
    every attempt from 65 on at ~1.84e-11s — a tight retry loop, which is the
    failure SPEC section 7's ceiling exists to prevent, not an instance of it.

    Computed in the LOG domain rather than as ``MAX_BACKOFF_DELAY / base_delay``.
    That ratio overflows to infinity for any base below ~1.67e-307, and falling
    back to a fixed 1023 then saturates *early*: ``base_delay=1e-307`` reaches
    only ~8.99s at exponent 1023, so returning the 30s ceiling there overstates
    the specified term instead of tracking it. The log form has no such cliff, so
    the numeric backstop is gone entirely rather than merely made rarer.
    """
    # log2 is correctly rounded but the subtraction is not, so the estimate can
    # land one either side of the true boundary. Both corrections are bounded and
    # evaluate the term with ldexp, which scales directly and never forms 2**e.
    exponent = max(math.ceil(math.log2(MAX_BACKOFF_DELAY) - math.log2(base_delay)), 0)
    while exponent > 0 and math.ldexp(base_delay, exponent - 1) >= MAX_BACKOFF_DELAY:
        exponent -= 1
    while math.ldexp(base_delay, exponent) < MAX_BACKOFF_DELAY:
        exponent += 1
    return exponent


def saturating_backoff(base_delay: float, attempt: int) -> float:
    """Exponential backoff for a 1-based attempt, saturating at MAX_BACKOFF_DELAY.

    The clamp is load-bearing rather than defensive. Python's ``**`` does not
    overflow — it promotes — so ``base_delay * (2 ** (attempt - 1))`` for a long
    failure streak either raises ``OverflowError`` converting an arbitrary-
    precision integer to a float, or hands ``time.sleep`` a delay measured in
    geological time. Neither is a retry.

    The exponent is compared against the point where the term reaches the
    ceiling *before* the power is evaluated, so no intermediate leaves the float
    range and the term saturates AT the ceiling for every positive base — the
    same contract Go, Kotlin and Swift get from comparing their multiplier
    against ``MAX_BACKOFF_DELAY / base`` before multiplying.

    Below that point the term is scaled with ``math.ldexp``, which computes
    ``base * 2**e`` directly. ``2**e`` would be an arbitrary-precision integer
    that raises OverflowError on conversion long before the *product* leaves the
    float range, which is what forced the fixed cap this replaces.
    """
    if base_delay <= 0:
        return 0.0
    exponent = max(attempt - 1, 0)
    if exponent >= _saturating_exponent(base_delay):
        return MAX_BACKOFF_DELAY
    return min(math.ldexp(base_delay, exponent), MAX_BACKOFF_DELAY)


@dataclass(frozen=True)
class ConfigRefusal:
    """Why one configuration entry is refused.

    Returned by :meth:`Config.development_http_host_refusal` and
    :meth:`Config.web_origin_refusal`, the checks the Config constructor applies.
    """

    #: The entry as given (its ``repr`` when it was not a string).
    entry: str
    #: Why it is refused, for a person to read.
    reason: str

    def __str__(self) -> str:
        return f"{self.entry!r}: {self.reason}"


def _refusal(entry: object, reason: str) -> ConfigRefusal:
    return ConfigRefusal(entry=entry if isinstance(entry, str) else _describe(entry), reason=reason)


def _describe(entry: object) -> str:
    # repr can raise (an int past the conversion limit, a hostile __repr__);
    # a check must return its refusal, not fail formatting it.
    try:
        return repr(entry)
    except Exception:
        return f"<{type(entry).__name__}>"


@dataclass(frozen=True)
class Config:
    """Configuration for the Basecamp API client."""

    base_url: str = DEFAULT_BASE_URL
    timeout: float = DEFAULT_TIMEOUT
    max_retries: int = DEFAULT_MAX_RETRIES
    base_delay: float = DEFAULT_BASE_DELAY
    max_jitter: float = DEFAULT_MAX_JITTER
    max_pages: int = DEFAULT_MAX_PAGES
    #: Hosts this client may reach over plain http, as it may localhost: a
    #: phone or simulator talking to a local Basecamp over a LAN name such as
    #: ``3.basecamp.10.0.1.1.nip.io``. Set it only in debug builds, in code;
    #: it is never read from the environment. Each entry is a bare host (no
    #: scheme, port, path or wildcard), matched exactly and case-insensitively,
    #: on any port. It exempts those hosts from HTTPS only, never from the
    #: same-origin checks. Any iterable of str; stored as a lowercased frozenset.
    development_http_hosts: Iterable[str] = frozenset()
    # Web origins that are this client's Basecamp beyond the ones its base URL
    # already implies: a staging, beta or local Basecamp's web app, e.g.
    # ("https://app.staging.example.com",). Production needs none.
    #
    # Basecamp writes some links (a message's bookmark_url) on its web origin,
    # so the *_by_link methods refuse such a link until its origin is listed,
    # and resolve_url reports it foreign. Listing an origin never sends it
    # anything: a link's path goes to the base URL's origin, credential and
    # all, whatever origin it came on. The list is there to catch a mistake, a
    # link from another environment or another site, which would otherwise act
    # on whatever has the same path here.
    #
    # Each entry is a scheme and an authority with no path, matched exactly,
    # port included: no wildcard, and no subdomain of a listed host. It is
    # https, unless its host is localhost or in development_http_hosts.
    # UsageError for any other. Never read from the environment.
    web_origins: Iterable[str] = ()

    def __post_init__(self) -> None:
        # Normalize trailing slash
        object.__setattr__(self, "base_url", self.base_url.rstrip("/"))
        object.__setattr__(
            self,
            "development_http_hosts",
            _security.normalize_development_http_hosts(self.development_http_hosts),
        )
        web_origins = web_origin_entries(self.web_origins)
        for origin in web_origins:
            refusal = Config.web_origin_refusal(origin, self.development_http_hosts)
            if refusal is not None:
                raise UsageError(f"web_origins entry refused: {refusal.reason}")
        object.__setattr__(self, "web_origins", web_origins)

        # HTTPS enforcement (skip for the default URL, localhost and a listed
        # development host)
        if self.base_url != DEFAULT_BASE_URL.rstrip("/") and not _security.permits_cleartext(
            self.base_url, self.development_http_hosts
        ):
            _security.require_https(self.base_url, "base URL")

        # Validation
        if self.timeout <= 0:
            raise ValueError("timeout must be positive")
        # bool is an int subclass; exclude it so True/False don't masquerade as a
        # retry count. A non-integer max_retries would make the total-attempt
        # bound fractional (e.g. 0.5 → zero requests), so reject it here.
        if isinstance(self.max_retries, bool) or not isinstance(self.max_retries, int):
            raise ValueError("max_retries must be an integer")
        if self.max_retries < 0:
            raise ValueError("max_retries must be non-negative")
        if self.base_delay < 0:
            raise ValueError("base_delay must be non-negative")
        if self.max_jitter < 0:
            raise ValueError("max_jitter must be non-negative")
        # The ``int`` annotation is not enforced at runtime, so this checks the
        # type as well as the sign. Without it ``max_pages=float("inf")`` is
        # accepted and the paginators' ``page < max_pages`` never terminates on
        # a self-referential Link header — the same unbounded walk TypeScript
        # had, and Ruby already rejects via ``is_a?(Integer)``. Go, Kotlin and
        # Swift get it from the compiler. A float like 2.5 is refused for the
        # same reason: a cap has to be a number the counter can arrive at.
        # ``bool`` is excluded for the same reason as ``max_retries`` above: it
        # is a subclass of ``int``, so ``max_pages=True`` otherwise passes and
        # yields a cap of ``True``, which every paginator reads as 1 — silently
        # returning the first page as the whole collection. ``False`` was
        # already refused, but only incidentally, by being ``0``.
        if isinstance(self.max_pages, bool) or not isinstance(self.max_pages, int) or self.max_pages <= 0:
            raise ValueError("max_pages must be a positive integer")

    @staticmethod
    def development_http_host_refusal(entry: object) -> ConfigRefusal | None:
        """Why ``entry`` cannot be a ``development_http_hosts`` entry, or None when it can.

        This is exactly the check the constructor applies to each entry (it
        raises :class:`~basecamp.errors.UsageError` with the reason where this
        returns a refusal), so an app building the list at run time can filter
        its candidates with it and never construct a Config that refuses them.
        An entry is a bare host: no scheme, port, path, query, fragment,
        userinfo or wildcard, not empty, and a host the transport can dial. A
        non-string entry is refused, not raised on. See SPEC.md section 9
        "Development Hosts".
        """
        _, reason = _security.check_development_http_host(entry)
        return None if reason is None else _refusal(entry, reason)

    @staticmethod
    def web_origin_refusal(origin: object, development_http_hosts: Iterable[object] = ()) -> ConfigRefusal | None:
        """Why ``origin`` cannot be a ``web_origins`` entry, or None when it can.

        This is exactly the check the constructor applies to each entry (it
        raises :class:`~basecamp.errors.UsageError` with the reason where this
        returns a refusal). An origin is a scheme and an authority with no
        path; it is https, unless its host is localhost or a development host.

        ``development_http_hosts`` is the list the Config will be built with.
        An entry of it counts only when :meth:`development_http_host_refusal`
        accepts it, and it is compared case-insensitively, so an app can pass
        its unfiltered candidates and get the answer for the Config it builds
        after filtering them. A single string, rather than a collection, raises
        :class:`~basecamp.errors.UsageError` as the constructor does. A
        non-string origin is refused, not raised on. See SPEC.md section 24
        "Web Origins".
        """
        hosts = frozenset(
            host
            for host, _ in map(
                _security.check_development_http_host, _security.development_http_host_entries(development_http_hosts)
            )
            if host is not None
        )
        reason = web_origin_refusal_reason(origin, hosts)
        return None if reason is None else _refusal(origin, reason)

    @classmethod
    def from_env(cls) -> Config:
        """Create a Config from environment variables."""
        return cls(
            base_url=os.environ.get("BASECAMP_BASE_URL", DEFAULT_BASE_URL),
            timeout=float(os.environ.get("BASECAMP_TIMEOUT", DEFAULT_TIMEOUT)),
            max_retries=int(os.environ.get("BASECAMP_MAX_RETRIES", DEFAULT_MAX_RETRIES)),
        )


def policy_backoff(policy: Any, attempt: int) -> float:
    """The delay before retry ``attempt + 1`` under an executor request's policy.

    Its base delay on its curve (exponential, linear or constant), saturating at
    MAX_BACKOFF_DELAY, before jitter.
    """
    seconds = max(policy.base_delay_ms, 0) / 1000.0
    if policy.backoff == "constant":
        return min(seconds, MAX_BACKOFF_DELAY)
    if policy.backoff == "linear":
        return min(seconds * attempt, MAX_BACKOFF_DELAY)
    return saturating_backoff(seconds, attempt) if seconds > 0 else 0.0
