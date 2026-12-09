from __future__ import annotations

import math
import os
from collections.abc import Iterable
from dataclasses import dataclass
from typing import Any

from basecamp import _security
from basecamp.resolve import normalize_web_origins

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
        object.__setattr__(self, "web_origins", normalize_web_origins(self.web_origins, self.development_http_hosts))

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
