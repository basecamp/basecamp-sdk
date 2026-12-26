# Basecamp Python SDK

[![PyPI](https://img.shields.io/pypi/v/basecamp-sdk)](https://pypi.org/project/basecamp-sdk/)
[![Test](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml)
[![Python 3.11+](https://img.shields.io/badge/python-3.11%2B-blue)](https://www.python.org/downloads/)

Official Python SDK for the [Basecamp API](https://github.com/basecamp/bc3-api).

**Upgrading to v0.14.0?** Read [MIGRATING.md](../MIGRATING.md) before you bump the version. `uploads.list_versions` entries now carry the version event's keys with the file nested under `"upload"`, and every 507 reports the new `ErrorCode.LIMIT_EXCEEDED` instead of the retryable `ErrorCode.API` — the interpreter surfaces neither change; only a `match` ending in `typing.assert_never` fails, and only under a static type checker (this package's own CI runs mypy). Coming from v0.12.0 or earlier, read v0.13.0's section too.

## Features

- **Full API coverage** — generated services covering projects, todos, messages, schedules, campfires, card tables, and more
- **OAuth 2.0 authentication** — PKCE support, token refresh, resource-first (RFC 9728 + RFC 8414) discovery
- **Static token authentication** — Simple setup for personal integrations
- **Automatic retry with backoff** — Exponential backoff with jitter, respects `Retry-After` headers
- **Pagination handling** — Automatic Link header-based pagination with `ListResult`
- **Structured errors** — Typed exceptions with error codes, hints, and CLI-friendly exit codes
- **Observability hooks** — Integration points for logging, metrics, and tracing
- **Webhook receiving** — deduplication and glob-based routing; an HMAC verifier for deliveries you sign yourself (Basecamp's are unsigned)
- **Async support** — Full async/await API via `AsyncClient` backed by httpx
- **File downloads** — Authenticated downloads with redirect following
- **Type hints** — Full type annotations for IDE support

## Requirements

- Python 3.11 or later
- [httpx](https://www.python-httpx.org/) (installed automatically)

## Installation

```bash
pip install basecamp-sdk
```

Or with [uv](https://docs.astral.sh/uv/):

```bash
uv add basecamp-sdk
```

## Getting a token

Every Basecamp API request carries an OAuth 2.0 access token. There is no API key and no personal access token, so even a throwaway script starts here:

1. Choose the grant that matches how your code runs:

| Your integration | Grant | Who refreshes the token |
|---|---|---|
| already holds a token you obtained elsewhere | **static token** — [`Static Token`](#static-token) | you do |
| can receive a browser redirect (web app, or a local callback server) | **authorization code + PKCE** — [`PKCE and Authorization URL`](#pkce-and-authorization-url) | `OAuthTokenProvider` |
| has no browser, but a person can approve on another device (CLI, headless server, TV) | **device flow** — [`Device Authorization Grant`](#device-authorization-grant-rfc-8628) | `basecamp.oauth.exchange.refresh_token`, echoing the token's `resource` — **not** `OAuthTokenProvider` |

The one-line rule: **a redirect URI you control → authorization code; no browser but someone to approve → device flow; a token already in hand → static token.** An unattended daemon or CI job fits none of the three on its own — the device flow needs a person to enter the user code at the verification URI — so provision a token out of band and hand it to the process as a static or refresh token.

2. Get the client credentials that grant needs:

- **Authorization code + PKCE** — register your own integration at **<https://launchpad.37signals.com/integrations>**. You get a client ID, a client secret, and whatever redirect URI you nominated.
- **Device flow** — nothing to register. It runs as the pre-registered public `basecamp-cli` client, which sends no secret, against the device endpoint that discovery returns. Launchpad advertises no device endpoint, so a client you register there is not the one this flow uses.
- **Static token** — nothing to register; you already hold the token.

`Client(access_token=...)` wraps the string in a `StaticTokenProvider`, which never refreshes — once the token expires every call fails with `401` until you supply a new one. Use it to get a first successful call, then move to a refreshing path before you ship — `OAuthTokenProvider` for an authorization-code token from Launchpad, or, for a device-flow token, `basecamp.oauth.exchange.refresh_token` echoing the stored `resource`. Do not hand a device-flow token to `OAuthTokenProvider`: it refreshes only against Launchpad and sends no `resource`, so it fails at the first expiry.

## Finding your account ID

Every API path is scoped to an account — `https://3.basecampapi.com/{accountId}/…` — so `for_account` needs that number before your first call. One token can reach several accounts, so ask the token which. `authorization` hangs off the *top-level* `Client` because the endpoint lives on the authorization server rather than the Basecamp API, and so takes no account context. It is pinned to Launchpad and `authorization.get()` accepts no override, which is right for a Launchpad-issued token; a **device-flow** token is issued by the discovered BC5 server, so fetch `/authorization.json` from that issuer yourself:

```python
import os
from basecamp import Client

client = Client(access_token=os.environ["BASECAMP_TOKEN"])

info = client.authorization.get()
# "bc3" is Basecamp; the same response also carries "hey" and other products,
# and they are not ordered — filter before you pick, or you may scope the
# client to a HEY account.
basecamp_accounts = [a for a in info["accounts"] if a["product"] == "bc3"]
for a in basecamp_accounts:
    print(f"{a['id']}: {a['name']}")

account = client.for_account(basecamp_accounts[0]["id"])
```

The response is a plain `dict` of parsed JSON. `info["expires_at"]` tells you how long the token has left, which is the quickest way to confirm a static token has not lapsed. On `AsyncClient`, the same call is `await client.authorization.get()`.

## Quick Start

```python
import os
from basecamp import Client

client = Client(access_token=os.environ["BASECAMP_TOKEN"])
account = client.for_account(os.environ["BASECAMP_ACCOUNT_ID"])

projects = account.projects.list()
for project in projects:
    print(f"{project['id']}: {project['name']}")
```

### Async

```python
import asyncio
import os
from basecamp import AsyncClient

async def main():
    async with AsyncClient(access_token=os.environ["BASECAMP_TOKEN"]) as client:
        account = client.for_account(os.environ["BASECAMP_ACCOUNT_ID"])
        projects = await account.projects.list()
        for project in projects:
            print(f"{project['id']}: {project['name']}")

asyncio.run(main())
```

## Configuration

### Environment Variables

Nothing here is read automatically. These apply only when you call `Config.from_env()`; a plain `Config()` reads no environment at all. They are also the only three environment variables the SDK reads anywhere — `from_env` does not consult `base_delay`, `max_jitter`, or `max_pages`, so those keep their defaults unless you pass them.

| Variable | Description | Default |
|----------|-------------|---------|
| `BASECAMP_BASE_URL` | API base URL | `https://3.basecampapi.com` |
| `BASECAMP_TIMEOUT` | Request timeout (seconds) | `30` |
| `BASECAMP_MAX_RETRIES` | Total attempts including the initial request | `3` |

`BASECAMP_TOKEN` and `BASECAMP_ACCOUNT_ID` appear in the examples above only because the caller reads them and passes the values in; the SDK never looks them up. Pass the token to `Client(access_token=...)` and the account ID to `for_account`.

### Programmatic Configuration

```python
from basecamp import Config

# Load from environment variables
config = Config.from_env()

# Or configure programmatically
config = Config(
    base_url="https://3.basecampapi.com",
    timeout=30.0,
    max_retries=3,
    base_delay=1.0,
    max_jitter=0.1,
    max_pages=10_000,
)

client = Client(access_token="...", config=config)
```

Configuration is immutable (frozen dataclass). Create a new `Config` to change settings.

### Local Development on a Device

The base URL must use HTTPS, except on localhost. An app on a phone or another machine reaches a local Basecamp over a LAN name instead, so name those hosts in `development_http_hosts` to let them use plain http too. Pass your application's development-mode flag to this helper, keeping it false in production. Do not use Python's `__debug__` as that flag: it is true in ordinary production runs too.

```python
from basecamp import Config


def basecamp_config(*, development: bool = False) -> Config:
    if development:
        return Config(
            base_url="http://3.basecamp.10.0.1.1.nip.io:3001",
            development_http_hosts={
                "3.basecamp.10.0.1.1.nip.io",
                "storage.3.basecamp.10.0.1.1.nip.io",
            },
        )
    return Config()  # Default HTTPS origin, empty development-host set.


config = basecamp_config()  # Production defaults; no HTTP exception.
```

Enable the exception only in development. It is code-only: `Config.from_env()` never reads it. Each entry is a bare host (no scheme, port, path, userinfo or wildcard; a malformed one raises `UsageError`), matched exactly and case-insensitively, on any port: listing `a.test` does not admit `x.a.test`. It exempts those exact hosts from HTTPS only, not from the same-origin checks: credentials still go only to the base URL's origin, and a Link, absolute URL or server-provided link to another listed host is refused. It is the client's version of Apple's ATS `NSExceptionDomains` and Android's `network_security_config` `cleartextTrafficPermitted` domain config.

### Your Own Transport and Per-Call Request Options

`Client(transport=...)` (an `httpx.BaseTransport`) and `AsyncClient(transport=...)` (an `httpx.AsyncBaseTransport`) send every API request through your transport. Every generated operation, sync and async, takes a keyword-only `request_options: RequestOptions | None = None` that carries per-call information to it:

- `values`: an opaque mapping under keys you own. The SDK never reads, logs or serializes it; your transport finds the whole `RequestOptions` in `request.extensions[REQUEST_OPTIONS_EXTENSION]` (`"basecamp.request_options"`).
- `headers`: extra headers sent on the call's requests. `Authorization`, `User-Agent`, `Accept` and `Content-Type` are the SDK's (any case), and naming one, or a name that is not an HTTP token, or a value with CR, LF or NUL, raises `UsageError` when the `RequestOptions` is built, so before anything is sent.
- `configure`: a callable receiving the `httpx.Request` just before it is sent, after the SDK's own headers (auth included). It may change anything but the request's origin, its method and its `Idempotency-Key`: a hook that changes any of them, or adds or removes the key, raises `UsageError` and that request is not sent. To send your own key, put it in `headers`.

The same options reach the transport on every request the call makes: each retry, the replay after a token refresh, every page of a list. Without options (or with an empty `RequestOptions()`) nothing changes and the extension is absent. Your transport carries API-origin traffic, download hop 1 included, and download hop 2 (the signed storage URL) too: hop 2 runs on a fresh client over your transport, with no `Authorization`, none of the API client's cookies, no request options and the SDK's `config.timeout`, so your proxy, TLS settings or mock apply to it. Hop 2 is a request to the storage host, so a transport that adds a credential itself would send that credential there too; authenticate in an `AuthStrategy` (or your executor), not in the transport. The SDK never closes your transport on a download: `client.close()` closes it, as before. The OAuth endpoints use their own clients. The hand-written composites (`update`/`edit`, `summarize`, the mention helpers, `uploads.download`) take `request_options` too and pass it to every request they make; `download_url` itself takes none.

```python
import httpx
from basecamp import REQUEST_OPTIONS_EXTENSION, Client, RequestOptions

CACHE_POLICY = object()  # your key; nothing else can name it

class AppTransport(httpx.BaseTransport):
    def __init__(self):
        self._inner = httpx.HTTPTransport()

    def handle_request(self, request):
        options = request.extensions.get(REQUEST_OPTIONS_EXTENSION)
        policy = options.values.get(CACHE_POLICY) if options else None
        if policy == "cache-only" and (cached := my_cache.get(str(request.url))):
            return cached
        return self._inner.handle_request(request)

client = Client(access_token="...", transport=AppTransport())
account = client.for_account(account_id)
projects = account.projects.list(
    request_options=RequestOptions(
        values={CACHE_POLICY: "cache-only"},
        headers={"X-Request-Tag": "home-screen"},
    )
)
```

### Bring Your Own Executor

An app that already owns its HTTP stack (its own auth, retry, cache and logging) can take over the whole send with an executor instead of a transport. `Client(executor=...)` takes any object with `execute(request: ExecutorRequest) -> ExecutorResponse`; `AsyncClient(executor=...)` takes one whose `execute` is `async`. The SDK still builds every request (URL, query, headers, body) and still maps every response to its errors, but:

- **One `execute` per call**, per page of a list. The SDK never retries, never replays after a 401, never follows a redirect and never caches. Hooks still fire: `on_request_start` once with `attempt == 1`, `on_retry` never.
- **No auth.** No token is needed to build the client, and the request carries no `Authorization`: your executor adds its own.
- `ExecutorRequest` carries `method`, `url`, `headers` (the SDK's descriptive headers plus your `RequestOptions.headers`), `body` (a `RequestBody`, or `None`), `idempotent`, `operation_id` (the API operation, e.g. `"GetProject"`), the call's `request_options`, and `retry_policy`: the operation's own `RetryPolicy` (`max_attempts`, 1 when it is not safe to retry; `retry_on` statuses; `base_delay_ms`; `backoff`). The SDK never retries under your executor; `retry_policy` is there so yours can retry exactly as the SDK's would.
- `headers` is the complete set. **Set** each one on your request, replacing whatever your stack would add under the same name; never append. An interceptor that adds its own `User-Agent` or `Accept` sends the header twice, and the conformance suite fails it. Send `Accept` and `Content-Type` unchanged. `User-Agent` is the one you may replace with your app's own; append the SDK's token to it (`f"MyApp/2.1 {request.headers['User-Agent']}"`) so the API can still tell which SDK version sent the request. Add headers of your own (`Authorization`) freely.
- An executor that revalidates its cache (sending `If-None-Match` or `If-Modified-Since`) answers the 304 itself with the stored 200. The SDK sent no validator, so a raw 304 handed back is `api_error`.
- Say so with `ExecutorResponse(…, not_modified=True)` on that stored 200: the origin answered *this* request 304. The SDK reads it on a GET answered 2xx and reports it to the request hooks as `RequestResult.from_cache`; anywhere else it is ignored. Leaving it `False` (the default) costs nothing but that report; set wrongly, on a fresh 200 or on an answer your cache served without asking the origin, it hides a change, and the conformance suite's `revalidation` case fails it. `DefaultExecutor` keeps no cache and never sets it; a wrapper that returns its response unchanged passes the flag on, and one that builds a new response decides for itself.
- Upload progress is a capability your executor declares: set `supports_upload_progress = True` on it only if it calls a `RequestBody`'s `on_progress` as bytes go out (`DefaultExecutor` and `AsyncDefaultExecutor` do). Without it, the conformance suite checks the uploaded bytes and not progress.
- The read an `edit` makes before its write (todos, todolists, documents, schedule entries) always sends `Cache-Control: no-cache`, replacing yours, and the write follows it. Honour `no-cache` in your cache: an edit's read served stale hands its block old values to decide on. `update` makes no read. Read-only composites (`summarize`, the mention helpers) keep your `Cache-Control`.
- Return every HTTP status as an `ExecutorResponse(status, headers, body, url=final_url)`; don't raise for a 404 or a 503. Raise `ExecutorCacheMiss` when a cache-only read finds nothing (the call raises `CacheMissError`, code `cache_miss`), `ExecutorTimeout` for a timeout (a retryable `NetworkError`), and anything else for a failed send: the call raises that same exception, unwrapped, so the error your app already handles (an offline state, a re-authentication prompt) reaches it as it is. The one exception is a download's first hop, where any other error becomes the fixed `NetworkError("Network error")`, because it may render the signed storage URL. An SDK error your executor raises (a wrapped `DefaultExecutor`'s `NetworkError`) passes as itself. Let `asyncio.CancelledError` propagate.
- `RequestOptions.configure` is refused with `UsageError` under an executor, and so is `transport=` alongside `executor=`. The OAuth and Launchpad authorization endpoints never go through an executor, and a download's second hop (the signed storage URL) runs on a client the SDK builds, with no credential and `config.timeout`; a `DefaultExecutor(transport=...)` you wrap carries hop 1, not hop 2.

`DefaultExecutor` (and `AsyncDefaultExecutor`) is the SDK's own stack, auth and retry included, as an executor you can wrap:

```python
from basecamp import Client, DefaultExecutor, ExecutorCacheMiss, ExecutorResponse

class AppExecutor:
    def __init__(self, cache, token):
        self.cache = cache
        self.inner = DefaultExecutor(access_token=token)

    def execute(self, request):
        cache_control = request.headers.get("Cache-Control", "")
        revalidate = "no-cache" in cache_control  # an edit's read, among others
        if request.method == "GET" and not revalidate and (hit := self.cache.get(request.url)):
            return hit
        if "only-if-cached" in cache_control:
            raise ExecutorCacheMiss()
        response = self.inner.execute(request)
        if request.method == "GET" and response.status == 200:
            self.cache.put(request.url, response)
        return response

client = Client(executor=AppExecutor(my_cache, token))
```

Check an executor against the contract with `basecamp.testing.run_executor_conformance(executor)` (or `await run_executor_conformance_async(executor)`). It runs the cases on a loopback server (`sends-as-given`, `statuses-pass-through`, `non-idempotent-once`, `write-redirect-not-followed`, `cache-miss`, `revalidation`, `error-keeps-stored`, `redirected-read-whole`, `streaming-body`, `cancellation`, `read-your-writes`, `fresh-after-store`, `late-304`, `errors-pass-through`) and returns a report: `report.passed`, `report.failures`, and `str(report)` for one line per case.

```python
from basecamp.testing import run_executor_conformance

report = run_executor_conformance(AppExecutor(InMemoryCache(), "token"))
assert report.passed, str(report)
```

### Streaming Uploads

`attachments.create` and `campfires.create_upload` take `body=RequestBody(...)` in place of `content=`/`content_type=`: `RequestBody.from_file(path, content_type=...)`, or `RequestBody.from_stream(open_chunks, content_type=..., length=..., on_progress=...)`, where `open_chunks` returns a fresh iterable of bytes each time it is called (an async iterable on `AsyncClient`). The SDK reopens the stream for every send, a retry or a replay after a token refresh included, sends `Content-Length` when the length is known, and calls `on_progress(sent, total)` as it goes. Under an app executor, progress is reported only if the executor declares it: check `client.supports_upload_progress` (always `True` on the SDK's own stack) and show an indeterminate state when it is `False`. Nothing in the SDK depends on `on_progress` firing.

## Authentication

### Static Token

```python
from basecamp import Client

client = Client(access_token="your-token")
```

### OAuth Token Provider

```python
from basecamp import Client, OAuthTokenProvider

provider = OAuthTokenProvider(
    access_token="...",
    client_id="your-client-id",
    client_secret="your-client-secret",
    refresh_token="...",
    expires_at=1234567890.0,
    on_refresh=lambda access, refresh, expires_at: save_tokens(access, refresh, expires_at),
)

client = Client(token_provider=provider)
```

The `OAuthTokenProvider` automatically refreshes expired tokens before each request.

### Custom Auth Strategy

Implement the `AuthStrategy` protocol for custom authentication:

```python
from basecamp import Client, AuthStrategy

class MyAuth:
    def authenticate(self, headers: dict[str, str]) -> None:
        headers["Authorization"] = "Bearer " + get_token()

client = Client(auth=MyAuth())
```

## OAuth 2.0

The SDK provides helpers for the full OAuth 2.0 authorization code flow with PKCE.

### Discovery

```python
from basecamp.oauth import discover_launchpad

config = discover_launchpad()
# config.authorization_endpoint  # Optional[str] — may be None (see below)
# config.token_endpoint
```

`config.authorization_endpoint` is now **optional** (`str | None`): device-only
authorization servers omit it, so authorization-code consumers MUST assert its
presence before use. `token_endpoint` stays required.

#### Resource-first discovery (RFC 9728 + RFC 8414)

BC5's Authorization Server metadata lives only at its canonical issuer (the web
host), not the API host. Discovery therefore starts from the **resource** and
composes with AS discovery. Two composable operations plus an orchestrator:

```python
from basecamp.oauth import (
    discover,                      # RFC 8414 AS metadata + issuer binding
    discover_protected_resource,   # RFC 9728 resource metadata (hop 1)
    discover_from_resource,        # orchestrator: selection + fallback
)

result = discover_from_resource("https://3.basecampapi.com")
if result.kind == "selected":
    config = result.config         # bound OAuthConfig from the selected issuer
else:  # result.kind == "fallback"
    config = discover_launchpad()  # result.reason explains why
```

**Selection.** Pass `expected_issuer="https://app.basecamp.com"` (the
production canonical issuer) for an explicit, authoritative choice (raises
`expected_issuer_unavailable` if it is not advertised — never a silent
fallback). Without it, the SDK identifies BC5 by exclusion: exactly one
non-Launchpad issuer is selected; two or more raise `ambiguous_issuers`; zero
falls back to Launchpad.

Pass bare origins — no trailing slash. Binding is code-point exact, and the
failure mode depends on which parameter carries the slash: a trailing-slash
`expected_issuer` fails the advertised-member lookup and raises a **hard**
`expected_issuer_unavailable`, while a trailing-slash *resource* origin breaks
the hop-1 resource binding and silently soft-falls back to Launchpad.

**Stage-sensitive fallback.** `discover_from_resource` returns a
`DiscoveryResult` that is either `selected` or a soft `fallback` whose `reason`
is one of **only** two `FallbackReason` values. Every hard case raises
`DiscoverySelectionError` (carrying a `.reason`) — no consumer may convert a
raise into a Launchpad request.

| Stage / failure | Outcome |
|---|---|
| Hop-1 fetch/parse fails, or `resource` mismatch | soft `resource_discovery_failed` → Launchpad |
| Valid metadata omits BC5 (absent / `[]` / only-Launchpad) | soft `no_as_advertised` → Launchpad |
| ≥2 non-Launchpad issuers, no `expected_issuer` | **raise** `ambiguous_issuers` |
| `expected_issuer` not advertised | **raise** `expected_issuer_unavailable` |
| BC5 committed → invalid issuer origin | **raise** `invalid_issuer_origin` |
| BC5 committed → AS-metadata fetch fails (5xx / network) | **raise** `as_fetch_failed` |
| BC5 committed → issuer binding mismatch | **raise** `issuer_mismatch` |
| BC5 committed → missing per-grant endpoint (consumer-asserted) | **raise** `capability_unavailable` |

`discover_protected_resource` preserves `authorization_servers` absent (`None`)
vs present-but-empty (`[]`) distinctly.

**SSRF hardening.** Both hops require HTTPS (localhost exempt), validate the
origin-root with the transport URL parser before any socket opens, suppress
redirects, bound the timeout, and read the body under a genuine streaming cap
that aborts before an oversized body is buffered. Non-2xx on either hop maps to
`api_error`.

**Timing contract.** A bounded OAuth request returns within its `timeout` plus
at most 1 second of cleanup grace, spent only when the request already missed
its deadline. Budget `timeout + 1` when folding these calls into your own
deadlines.

### PKCE and Authorization URL

```python
from basecamp.oauth import generate_pkce, generate_state, build_authorization_url

pkce = generate_pkce()
state = generate_state()

url = build_authorization_url(
    endpoint=config.authorization_endpoint,
    client_id="your-client-id",
    redirect_uri="https://yourapp.com/callback",
    state=state,
    pkce=pkce,
)
# Redirect user to url
```

### Token Exchange

```python
from basecamp.oauth import exchange_code

token = exchange_code(
    token_endpoint=config.token_endpoint,
    code="authorization-code-from-callback",
    redirect_uri="https://yourapp.com/callback",
    client_id="your-client-id",
    client_secret="your-client-secret",
    code_verifier=pkce.verifier,
)
# token.access_token, token.refresh_token, token.expires_at
```

### Token Refresh

```python
from basecamp.oauth import refresh_token

new_token = refresh_token(
    token_endpoint=config.token_endpoint,
    refresh_tok=token.refresh_token,
    client_id="your-client-id",
    client_secret="your-client-secret",
    # Echo the stored token's RFC 8707 resource indicator. BC5 multi-account
    # refresh tokens (e.g. basecamp-cli device logins) REJECT a refresh
    # without it (400 invalid_request); it is sent only when set.
    resource=token.resource,
)
# A refresh response MAY omit resource (binding unchanged) AND refresh_token
# (no rotation) — carry BOTH forward when persisting, or the next refresh
# loses its token:
#   stored_resource = new_token.resource or token.resource
#   stored_refresh  = new_token.refresh_token or token.refresh_token
```

### Launchpad Legacy Format

Basecamp's Launchpad uses a non-standard token format. Pass `use_legacy_format=True` for compatibility:

```python
token = exchange_code(
    token_endpoint=config.token_endpoint,
    code=code,
    redirect_uri=redirect_uri,
    client_id=client_id,
    client_secret=client_secret,
    code_verifier=pkce.verifier,
    use_legacy_format=True,
)
```

### Device Authorization Grant (RFC 8628)

For input-constrained clients (CLIs, TVs), the device flow trades a redirect for
a user code the person enters on another device. `perform_device_login` accepts
an already-selected `OAuthConfig` (from discovery), guards the device capability,
requests a code, surfaces it through your `display` hook, then polls for a token.

The device grant lives on BC5's authorization server, not Launchpad — so the
config MUST come from resource-first discovery. Launchpad advertises no device
authorization endpoint, and the capability guard rejects it before any request.

```python
from basecamp import Client
from basecamp.oauth import discover_from_resource, perform_device_login

result = discover_from_resource("https://3.basecampapi.com")
if result.kind != "selected":
    raise RuntimeError(f"device flow requires a discovered AS (got fallback: {result.reason})")
config = result.selected_config()  # enforces the selected-result invariant, typed OAuthConfig

def show(auth):
    print(f"Visit {auth.verification_uri} and enter code: {auth.user_code}")

token = perform_device_login(config, "basecamp-cli", display=show)
# Use the token to build a client — never print or log its value.
client = Client(access_token=token.access_token)
```

The capability guard requires both `config.device_authorization_endpoint` and
`"urn:ietf:params:oauth:grant-type:device_code"` in `config.grant_types_supported`;
otherwise it raises `DeviceFlowError(reason="unavailable")` before any request.
An omitted `scope` lets the server apply its default (`read`) — prefer pinning
it explicitly with `scope="read"`. The returned token MAY carry an RFC 8707
`resource` indicator (`token.resource`) — persist it and echo it on refresh
(see Token Refresh above).

The two building blocks compose directly when you want finer control:

```python
import time

from basecamp.oauth import request_device_authorization, poll_device_token

# `device_authorization_endpoint` is optional on a discovered config (device-only
# servers omit it). `perform_device_login` guards this for you; when composing the
# building blocks yourself, assert the capability before requesting a code.
endpoint = config.device_authorization_endpoint
if endpoint is None:
    raise RuntimeError("selected AS advertises no device_authorization_endpoint")

auth = request_device_authorization(endpoint, "basecamp-cli")

# The code's lifetime starts at issuance, not after display: anchor before the
# display hook and poll with the remaining lifetime, so a slow display eats into
# the deadline instead of extending it. (`perform_device_login` does this for you.)
issued_at = time.monotonic()
show(auth)
token = poll_device_token(
    config.token_endpoint,
    "basecamp-cli",
    auth.device_code,
    auth.interval,
    auth.expires_in - (time.monotonic() - issued_at),
    # The EXACT issuance-anchored deadline: a suspension between the remaining
    # computation above and poller entry must not extend the code lifetime.
    deadline_at=issued_at + auth.expires_in,
)
```

`poll_device_token` runs the RFC 8628 §3.5 loop: it waits at least `interval`
seconds, honors `slow_down` (sustained +5s) and `authorization_pending`, backs
off exponentially on connection timeouts, and enforces a monotonic expiry
deadline. Pass `should_cancel` (any `() -> bool`, e.g. `threading.Event.is_set`)
for cooperative cancellation. The `clock` and `sleep` seams are injectable for
deterministic tests.

A terminal device-flow outcome raises `DeviceFlowError` carrying one of these
five `.reason` values, with the parent error category derived from it:

| `reason` | `.code` | Retryable |
|----------|---------|-----------|
| `access_denied` | `auth_required` | no |
| `expired` | `auth_required` | no |
| `transport` | `network` | yes |
| `unavailable` | `validation` | no |
| `cancelled` | `usage` | no |

Only these five outcomes are `DeviceFlowError`. A malformed response from an
otherwise-successful round-trip — an unparseable body, a `2xx` missing
`access_token`, or an unrecognized `error` code — is a server fault, not a
device-flow outcome, so it raises `OAuthError` with type `api_error` instead.
`.reason`-derived retryability is authoritative: only `transport` retries, and a
caller cannot override it.

### Token Expiry

```python
from basecamp.oauth import OAuthToken

token = OAuthToken(access_token="...", expires_in=7200)
token.is_expired()                 # False
token.is_expired(buffer_seconds=60)  # True if expiring within 60s
```

## Services

All services are constructed from an `AccountClient`, obtained via `client.for_account(account_id)`. Every service under `basecamp/generated/services/` is reachable as an accessor on the account client — `account.projects` — and the table below covers the common ones; see that directory for the full set.

| Category | Service | Accessor |
|----------|---------|----------|
| **Projects** | Projects, [logo upload and removal](../PROJECT-LOGOS.md) | `account.projects` |
| | Templates | `account.templates` |
| | Tools | `account.tools` |
| | People | `account.people` |
| **To-dos** | Todos | `account.todos` |
| | Todolists | `account.todolists` |
| | Todosets | `account.todosets` |
| | TodolistGroups | `account.todolist_groups` |
| | HillCharts | `account.hill_charts` |
| **Messages** | Messages | `account.messages` |
| | MessageBoards | `account.message_boards` |
| | MessageTypes | `account.message_types` |
| | Comments | `account.comments` |
| **Chat** | Campfires | `account.campfires` |
| | Pings | `account.pings` |
| | Embeds | `account.embeds` |
| **Scheduling** | Schedules | `account.schedules` |
| | Timeline | `account.timeline` |
| | Lineup | `account.lineup` |
| | Checkins | `account.checkins` |
| **Files** | Vaults | `account.vaults` |
| | Documents | `account.documents` |
| | Uploads | `account.uploads` |
| | Attachments | `account.attachments` |
| **Card Tables** | CardTables | `account.card_tables` |
| | Cards | `account.cards` |
| | CardColumns | `account.card_columns` |
| | CardSteps | `account.card_steps` |
| | Wormholes | `account.wormholes` |
| **Client Portal** | ClientApprovals | `account.client_approvals` |
| | ClientCorrespondences | `account.client_correspondences` |
| | ClientReplies | `account.client_replies` |
| | ClientVisibility | `account.client_visibility` |
| **Automation** | Webhooks | `account.webhooks` |
| | Subscriptions | `account.subscriptions` |
| | Events | `account.events` |
| | Boosts | `account.boosts` |
| | Subtasks | `account.subtasks` |
| **Reporting** | Search | `account.search` |
| | Reports | `account.reports` |
| | Timesheets | `account.timesheets` |
| | Recordings | `account.recordings` |
| **Email** | Forwards | `account.forwards` |

The `authorization` service is on the top-level `Client`:

```python
auth = client.authorization.get()
```

All service methods use keyword-only arguments:

```python
# All parameters after * are keyword-only
todo = account.todos.get(todo_id=123)
project = account.projects.create(name="My Project", description="A new project")
todos = account.todos.list(todolist_id=456, status="active")
```

## Downloading Files

Fetch an upload's file content in one call. The SDK fetches the upload
metadata, then follows the authenticated-hop + 302 flow against the signed
storage URL.

```python
# Sync
result = account.uploads.download(upload_id=1069479400)
with open("uploaded.bin", "wb") as f:
    f.write(result.body)

# Async
result = await account.uploads.download(upload_id=1069479400)
```

For any authenticated download URL (e.g. a `download_url` you already
have in hand), use `AccountClient.download_url` /
`AsyncAccountClient.download_url`:

```python
result = account.download_url(url)          # sync
result = await account.download_url(url)    # async
```

## Server-provided links

Basecamp hands out URLs for acting on a resource: a recording's `bookmark_url`,
a notification's `unread_url`, a to-do's `completion_url`. Each kind of link
has a type (`BookmarkLink`, `UnreadLink`, `BubbleUpLink`, `StarLink`,
`SubscriptionLink`, `TodoCompletionLink`, `SubtaskCompletionLink`), the model
members are annotated with it, and every operation that acts on a kind has a
`*_by_link` sibling that sends that operation to the link:

```python
from basecamp import BookmarkLink

message = account.messages.get(message_id=42)
account.bookmarks.bookmark_readable_by_link(message["bookmark_url"])

for notification in account.my_notifications.get_my_notifications()["unreads"]:
    account.my_notifications.mark_readable_read_by_link(notification["unread_url"])

# A link stored as a string is rebuilt with its type:
account.bookmarks.delete_bookmark_by_link(BookmarkLink(saved_url))
```

A sibling takes the operation's body members (`create_bubble_up_by_link(link,
at="tomorrow")`) and returns what the id-addressed method returns, through the
same hooks, retries and errors, and takes `request_options=` like every
generated method: under `Client(executor=...)` the executor receives it as it
receives the id-addressed call, the link's URL as its request URL. Before anything is sent the link must be an
absolute URL on the client's Basecamp (a link on `app.basecamp.com` is sent to
`3.basecampapi.com`), in this client's account, and shaped like its
kind; otherwise `UsageError` is raised. A link of the wrong kind is a mypy
error where the service's type is known.

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in `web_origins`:

```python
config = Config(
    base_url="https://staging-api.example.com",
    web_origins=["https://staging.example.com"],
)
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. A malformed one raises `UsageError`.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

## Resolving Basecamp URLs

A Basecamp URL from outside your program (a tapped deep link, a push
notification's target, an `app_url`) resolves to the read it addresses,
offline: `resolve_url` sends nothing and never guesses. It is synchronous on
both `AccountClient` and `AsyncAccountClient`, and every outcome is a frozen
dataclass:

```python
from basecamp import (
    ResolvedForeign,
    ResolvedInvalid,
    ResolvedOtherAccount,
    ResolvedResource,
    ResolvedUnrecognized,
    ResourceKind,
    ResourceRef,
)

match account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2#__recording_3"):
    case ResolvedResource(resource=ResourceRef(kind=ResourceKind.TODO) as todo):
        todo.operation    # "GetTodo"
        todo.bucket_id    # 1
        todo.params       # {"todoId": 2}, the operation's labels as the spec names them
        todo.anchor       # 3: the recording the page was scrolled to, of unknown kind
        todo.has_unapplied_query  # False; True when a report or listing link carried a query
                                  # (a timesheet's dates) the ref doesn't: apply it or open the URL
        account.todos.get(**todo.kwargs)    # kwargs: {"todo_id": 2}
    case ResolvedOtherAccount(account_id=other):
        ...  # route it to that account's client, for_account(other)
    case ResolvedUnrecognized() | ResolvedForeign() | ResolvedInvalid():
        ...  # open it in a web view, or not at all
```

A `ResolvedResource` carries the account and a `ResourceRef`, the address the
URL spells, not a promise the record exists: the generated read finds out.
The ref's `kind` is a `ResourceKind` (`StrEnum`,
one member per addressable read), `operation` the generated operation id, and
`kwargs` the same values keyed by the generated method's parameter names. An
occurrence's `date` is a `YYYY-MM-DD` string. The result's `account_id` is the account
as bc3 writes it in a path, zero-padded to seven digits.

URLs on the base URL's origin are accepted, and for a client on production
(https, default port) on all of `3.basecampapi.com`, `api.basecamp.com`,
`3.basecamp.com` and `app.basecamp.com`. A staging or local bc3's app origin goes in
`Config(web_origins=...)`, or to one call as `origins=["https://staging.example.com"]`; a malformed one (a path, userinfo,
plain http on a host that is neither localhost nor a configured development
host) raises `UsageError`. The route table is generated from the spec
(SPEC.md §25); a path not in it is `ResolvedUnrecognized`.

## Recording Summaries and Mentions

`account.recordings.summarize` turns the pointer an account event feed row or a
webhook carries — a bucket id, a recording id, and the event type or recording
type — into one compact projection, through the single typed read that type
names. It is for deciding something about a recording without paying for its
full payload.

```python
summary = account.recordings.summarize(
    bucket_id=2085958499,
    recording_id=1069479361,
    event_type="comment.created",       # or recording_type="Comment"
)

summary["type"]                  # "Comment"
summary["title"]                 # "Re: We won Leto!"
summary["content"]               # the rich text, in full
summary["mentioned_person_ids"]  # [1049715915]
summary["campfire_id"]           # the Campfire a chat line was found under
```

`recording_type` is the recording's own type as BC3 spells it and wins over
`event_type` when both are given. The routed set is deliberate rather than
exhaustive — ask for it rather than hard-coding it:

```python
from basecamp import summarizable_event_types, summarizable_recording_types
```

Anything outside it raises `UnknownRecordingTypeError`, and `boost.*` raises
`NoRecordingTypeError` (the feed row points at the boost's target and does not
carry its type). Both refuse before any request is made.

A chat line is the one type whose read needs an id the pointer does not carry,
so its Campfire is discovered first: the bucket's project dock, then the
account-wide Campfire listing filtered to the bucket, each cached ten minutes on
the `Client`. Three outcomes are kept apart, because a consumer does different
things with them:

| Outcome | Meaning |
|---------|---------|
| any non-404 from a candidate | that read failed — raised as itself, and no further candidate is tried |
| `RecordingUnresolvedError` | every visible candidate answered 404: the line is under no Campfire you can currently see |
| `CampfireDiscoveryIncompleteError` | candidates were left unsearched, so nothing can be reported absent |

BC3 answers 404 both for a line that is not there and for a Campfire you may no
longer see, so "unresolved" means the second sentence above and nothing
stronger; `error.stale_campfire_ids` names the candidates a refreshed dock or
listing no longer shows.

### Mentions

A mention is a `<bc-attachment>` whose `sgid` is the person's
`attachable_sgid`. To post one, name the people by id and let the SDK resolve
them:

```python
comment = account.comments.create_with_mentions(
    recording_id=1069479351,
    content="<div>On it.</div>",
    mentions=[1049715915],
)

# Or expand without posting — the same markup works in a rich-text Campfire line.
content = account.comments.expand_mentions(content="<div>On it.</div>", person_ids=[1049715915])
```

Every id is read through `people.get` first, so a lookup that fails posts
nothing. To read mentions back out of rich text:

```python
from basecamp import mentioned_person_ids

mentioned_person_ids(summary["content"])  # [1049715915]
```

The two sides are deliberately asymmetric. Reading *describes* what a text says
it mentions: an sgid's signature cannot be verified outside BC3, so the ids are
reported, never treated as proof. Writing therefore never lets an sgid already
in the content stand in for the authoritative people read — it deduplicates on
the exact `attachable_sgid` that read returned, so a forged or stale tag naming
the right person cannot suppress the real mention.

## Pagination

Paginated methods return a `ListResult`, which is a `list` subclass with a `.meta` attribute:

```python
projects = account.projects.list()

# ListResult is a list - iterate directly
for project in projects:
    print(project["name"])

# Access pagination metadata
print(projects.meta.total_count)   # total items across all pages
print(projects.meta.truncated)     # True if items beyond those returned were available

# Standard list operations work
print(len(projects))
first = projects[0]
sliced = projects[:5]
```

Pagination is automatic. The SDK follows Link headers and collects all pages up to `config.max_pages` (default: 10,000).

Every paginated method also accepts a `max_items` keyword to cap how many items are collected. Collection stops as soon as the cap is met, without fetching further pages. Zero or negative values disable the cap, as in the other SDKs:

```python
recent = account.projects.list(max_items=50)
print(recent.meta.truncated)  # True only if more items were available
```

`meta.truncated` is `True` only when items beyond those returned were available — items were dropped by `max_items`, or the last-fetched page still advertised a next page when collection stopped (at `max_items` or the `max_pages` safety cap). When it is `False`, the result is definitely complete.

### The `page` keyword

A positive `page` selects exactly that page: one request, that page's items,
no link-following.

```python
page_3 = account.projects.list(page=3)
print(page_3.meta.truncated)  # True when a further page existed
```

Omit `page` (or pass `0`) to auto-paginate the whole collection. `max_items`
still trims a pinned page.

All six SDKs share these semantics — one request, that page only, no
link-following. See SPEC section 8.

### Single-page reads

Every auto-paginating method has a `_page` sibling (`list_page`,
`person_progress_page`, ...) that sends exactly one request and returns a
`Page`: `items`, `next` (the continuation for the following page, or
`None` on the last), `total_count` (`X-Total-Count`, or `None` when the
header is absent or is not a plain non-negative integer) and `has_next`. It takes the walking method's arguments
except `max_items`, plus `continuation`:

```python
page = account.projects.list_page(status="active")
for project in page.items:
    print(project["name"])

# The continuation is a plain string: persist it as is, hand it back later.
saved = page.next
if saved is not None:
    later = account.projects.list_page(continuation=saved)
```

A non-empty continuation wins: the call's filters and `page` are ignored and
the continuation's own query is used. `None` or an empty string reads the first
page, where a positive `page` starts the reads (0 or a negative `page` pins
nothing and is not sent). A continuation is an absolute URL on the configured
base URL's origin; anything else raises `UsageError` before a request is sent.
Treat it as opaque. A `Page` is a value: its `items` are a tuple, and an empty
page is still truthy, since it can carry a `next`. Wrapped
lists return their usual dict with the paginated member as a `Page`
(`account.reports.person_progress_page(person_id=1)["events"]`).

## Error Handling

```python
from basecamp import Client, NotFoundError, RateLimitError, AuthError, BasecampError

client = Client(access_token="...")
account = client.for_account("12345")

try:
    project = account.projects.get(project_id=999)
except NotFoundError as e:
    print(f"Not found: {e}")
    print(f"HTTP status: {e.http_status}")
    print(f"Request ID: {e.request_id}")
except RateLimitError as e:
    print(f"Rate limited, retry after: {e.retry_after}s")
except AuthError as e:
    print(f"Authentication failed: {e.hint}")
except BasecampError as e:
    print(f"API error [{e.code}]: {e}")
```

### Error Hierarchy

All exceptions inherit from `BasecampError`:

| Exception | `ErrorCode` value | HTTP Status | Retryable |
|-----------|-------------------|-------------|-----------|
| `UsageError` | `usage` | - | No |
| `NotFoundError` | `not_found` | 404 | No |
| `AuthError` | `auth_required` | 401 | No |
| `ForbiddenError` | `forbidden` | 403 | No |
| `RateLimitError` | `rate_limit` | 429 | Yes |
| `NetworkError` | `network` | - | Yes, except a keyed create's (see [Idempotency Keys](#idempotency-keys)) |
| `ApiError` | `api_error` | 5xx, other | Yes for any 5xx (507 is `LimitExceededError`); No otherwise |
| `AmbiguousError` | `ambiguous` | - | No |
| `ValidationError` | `validation` | 400, 422 | No |
| `LimitExceededError` | `limit_exceeded` | 507 | No |
| `NotConfirmedError` | `api_error` (match the class, not the code) | the read's own | No |
| `OutcomeUnknownError` (an `ApiError`) | `api_error` (match the class, not the code) | 409, 410 refusing an `Idempotency-Key` | No |

Every `BasecampError` provides:
- `code` - `ErrorCode` enum value
- `hint` - Human-readable suggestion
- `http_status` - HTTP status code (if applicable)
- `retryable` - Whether the error is safe to retry. This is a classification hint for your own code, not a prediction of transport behavior: for Basecamp API operations, what actually gets retried is the operation's declared status set (see [Retry Behavior](#retry-behavior)), so a 500 reports `retryable=True` but is not retried
- `retry_after` - Seconds to wait before retry (for rate limits)
- `request_id` - Server request ID (if available)
- `exit_code` - CLI-friendly exit code (`ExitCode` enum)

### Validation Errors

Basecamp rejects invalid writes with a body keyed by field. The SDK folds those
messages into the message and `ValidationError` keeps the raw map in
`field_errors`, so you can drive a form without re-parsing the message:

```python
from basecamp import ValidationError

try:
    account.calendars.update_calendar(calendar_id=calendar_id, calendar={"color": "chartreuse"})
except ValidationError as e:
    print(e)  # "color: is not a valid color"

    for field, messages in (e.field_errors or {}).items():
        for message in messages:
            print(f"  {field} {message}")
```

`field_errors` is `None` for every other error shape, and its messages are the
raw ones — the message is capped at 500 bytes, the map is not.

## Retry Behavior

The SDK automatically retries failed requests with exponential backoff:

- **Which statuses** - For Basecamp API operations, only the statuses that operation declares retryable. Every operation declares `429, 503`, and the declared set is exhaustive: a status outside it — **including 500, 502, and 504** — is surfaced to you on the first attempt rather than retried
- **GET requests** - Retried on the declared statuses above, plus `NetworkError`, which carries no HTTP status and so is governed by its error classification instead
- **Idempotent mutations** - Operations marked idempotent in the OpenAPI metadata also retry through the same path
- **Non-idempotent mutations** - NOT retried to prevent duplicate operations, unless the client's API origin honours `Idempotency-Key` (see [Idempotency Keys](#idempotency-keys))
- **401 responses** - Token refresh attempted, then single retry for all methods (regardless of idempotency)
- **Backoff** - Exponential with jitter (`base_delay * 2^(attempt-1) + random() * max_jitter`)
- **Retry-After** - Respected for 429 responses (overrides calculated backoff)
- **Max retries** - `min(config.max_retries, the operation's declared maximum)`. `config.max_retries` is a total attempt count including the initial request (default: 3 attempts; `0` means a single request with no retry). An operation declaring a lower maximum wins — the declared value can only lower the cap, never raise it
- **`client.authorization.get()`** - The Launchpad authorization endpoint is not a Basecamp API operation, so it carries no declared policy and neither rule above applies to it. It retries whatever `retryable` reports — **including 500, 502 and 504** — bounded only by `config.max_retries`

## Read-Your-Writes and Idempotency Keys

### Read-Your-Writes

A write followed by a read can be answered by a database replica that has not
applied the write yet. A server that supports it answers each write with a
`Fresh-After` token; the client keeps the tokens its writes earned in a jar,
for 15 seconds, and sends them (with `Cache-Control: no-cache`) on its next
GETs, every page of a walk included, so the server can read from a copy that
already has the write. The jar is per `Client` (or `AsyncClient`), shared by
its account clients, and safe across threads and tasks. Nothing is sent on a
write, a cache-only read (`Cache-Control: only-if-cached`), or off the API
origin, and with no token held a request is exactly what it was before.

To confirm a write, read with `freshness="require"`: a read the server does not
answer `Freshness: fresh` raises `NotConfirmedError` (`freshness` is `"stale"`
or `"unknown"`; `http_status` is the read's). Keep your pending
state and try again later; once no token is live (15 s after the write), fall
back to what you did before. Against a server that sends no tokens, `require`
always fails, so it is opt-in. `freshness="omit"` sends no tokens (a
background poller), and still captures them.

```python
from basecamp import NotConfirmedError, RequestOptions

account.todos.complete(todo_id=todo_id)
try:
    todo = account.todos.get(todo_id=todo_id, request_options=RequestOptions(freshness="require"))
except NotConfirmedError:
    ...  # keep the row shown as completed; the server has not caught up yet
```

`client.fresh_after` is the jar's handle, for traffic the SDK does not send:
`tokens()` lists the live tokens, oldest first; `absorb(token)` adds one
received elsewhere (a value outside the token grammar raises `UsageError`);
`clear()` drops them all.

### Idempotency Keys

Every POST of a create the SDK does not already retry carries an
`Idempotency-Key`: a lowercase version 7 UUID in double quotes, whose first 48
bits are the time it was minted. It is minted once per call, at its first send,
so every attempt of that call (retries and the 401 refresh replay) sends the
same value. To resend a create after a restart, mint your own UUIDv7 at the
write's first send, persist it with your pending record, and pass it as the
caller header on every send. A caller's key is sent exactly as given, bare or
quoted (the SDK neither adds nor strips quotes); only a value no header can
carry as a key (empty, over 257 characters, or with a character outside
printable ASCII) is refused with `UsageError` before sending:

```python
options = RequestOptions(headers={"Idempotency-Key": '"00000000-0000-7000-8000-000000000001"'})
account.todos.create(todolist_id=todolist_id, content="Ship it", request_options=options)
```

Each client learns from its API origin whether keys are honoured, shared by
its account clients and kept in memory for the client's lifetime: a response
carrying `Idempotency-Key-Honored: ?1`, at any status, makes the origin
honoured; a 2xx without it makes it not honoured. While it is honoured, a
create retries like any retryable operation, under its declared retry policy
and with the same key: on its declared statuses, on a network error, and on a
409 `idempotency_in_progress` (the first attempt is still running), honouring
`Retry-After`. That is read at every retry decision.

While the client does not know yet, a create whose response is lost (a
network error or timeout after the request may have been sent) sends one
`GetMyProfile` on the same account to find out, with no `Fresh-After` and none
of the create's headers. If its answer says keys are honoured, the create
retries under the same key; otherwise the create's own error is raised. It is
sent only when the create could still be resent: the client retries
(`max_retries` above 1), the operation has an attempt left, and the body can be
sent again. Never after a status, a 5xx included (it is the server's answer),
never after a failure to connect (the request never left), and never under an
app executor, whose retries are its own.

A server that honours keys may refuse one:

- a 409 `idempotency_outcome_unknown` or `idempotency_unreplayable`, or a 410
  `idempotency_key_expired`, raises `OutcomeUnknownError`: the create may or
  may not have happened. It is an `ApiError`, so `except ApiError` still
  catches it, and keeps `code` `api_error` (match the class, not the code); it
  carries `idempotency_key` (the key sent) and `http_status`, is never
  retryable, and its `exit_code` is 7;
- a 400 `idempotency_unsupported` refusing a key the SDK minted sends the
  request once more without it (under an app executor too); a caller's key
  fails as any 400.

Every other error a create fails with keeps its type and code and carries the
key it sent as `BasecampError.idempotency_key` (`None` on every other request),
so the create can be resent by hand under it. A lost response raises
`NetworkError` with `retryable` false: a blind resend to a server that ignores
keys would create twice.

**Against today's servers, the only changes on the wire are the
`Idempotency-Key` header on non-idempotent POSTs, and one `GetMyProfile` after
a create's lost response on a client that has had no 2xx yet**: no create
is ever resent, and the errors are the ones they were.

## Observability

### Console Hooks

```python
from basecamp import Client
from basecamp.hooks import console_hooks

client = Client(access_token="...", hooks=console_hooks())
# Logs all operations and requests to stderr
```

### Custom Hooks

Subclass `BasecampHooks` and override the methods you need:

```python
from basecamp import Client
from basecamp.hooks import BasecampHooks, OperationInfo, OperationResult, RequestInfo, RequestResult

class MyHooks(BasecampHooks):
    def on_operation_start(self, info: OperationInfo):
        print(f"-> {info.service}.{info.operation}")

    def on_operation_end(self, info: OperationInfo, result: OperationResult):
        status = "ok" if result.error is None else "error"
        print(f"<- {info.service}.{info.operation} {status} ({result.duration_ms}ms)")

    def on_request_start(self, info: RequestInfo):
        print(f"   {info.method} {info.url} (attempt {info.attempt})")

    def on_request_end(self, info: RequestInfo, result: RequestResult):
        print(f"   {result.status_code} ({result.duration:.3f}s)")

    def on_retry(self, info: RequestInfo, attempt: int, error: BaseException, delay: float):
        print(f"   retry {attempt} in {delay:.1f}s: {error}")

    def on_paginate(self, url: str, page: int):
        print(f"   page {page}: {url}")

client = Client(access_token="...", hooks=MyHooks())
```

### Chaining Hooks

```python
from basecamp.hooks import chain_hooks, console_hooks

combined = chain_hooks(console_hooks(), MyHooks())
client = Client(access_token="...", hooks=combined)
```

`chain_hooks` composes multiple hooks. `on_end` callbacks fire in reverse order (LIFO).

### Hook Safety

Hook exceptions are caught and logged to stderr. A failing hook never interrupts SDK operations.

## Webhooks

Basecamp does not sign webhook deliveries: a delivery carries no signature header, and a webhook has no secret. Authenticate a delivery by an unguessable token in the `payload_url` you register, checked before you hand the request to the receiver. On top of that check, not instead of it, treat the payload as a hint: read the recording it names through the client before acting on it. SPEC.md §15 has the details.

### Receiver

```python
from basecamp.webhooks import WebhookReceiver

# No secret: Basecamp's deliveries carry no signature to verify.
receiver = WebhookReceiver()

def handle_todos(event):
    print(f"Todo event: {event['kind']}")

def handle_message(event):
    print(f"New message: {event['recording']['title']}")

def handle_all(event):
    print(f"Event: {event['kind']}")

receiver.on("todo_*", handle_todos)
receiver.on("message_created", handle_message)
receiver.on_any(handle_all)

# In your web framework handler:
result = receiver.handle_request(
    raw_body=request.body,
    headers=dict(request.headers),
)
```

### Signature Verification

The receiver verifies a signature only when you give it a `secret`, and then rejects any request without a valid `X-Basecamp-Signature`, which is every delivery Basecamp sends. Use it only when something of your own in front of the receiver (a relay that re-signs each delivery) adds that header.

```python
from basecamp.webhooks import verify_signature, compute_signature

# Verify a webhook signature (returns bool)
if not verify_signature(
    request.body,
    "your-webhook-secret",
    request.headers["X-Basecamp-Signature"],
):
    raise ValueError("Invalid webhook signature")

# Compute a signature
sig = compute_signature(request.body, "your-webhook-secret")
```

### Middleware

```python
def log_events(event, next_fn):
    print(f"Processing: {event['kind']}")
    return next_fn()

receiver.use(log_events)
```

### Deduplication

The receiver automatically deduplicates events by `event["id"]` using an LRU window (default: 1,000 events). Configure with `dedup_window_size`:

```python
receiver = WebhookReceiver(dedup_window_size=5000)
```

## Async Support

Every service method has a sync and async variant. The async client mirrors the sync API:

```python
from basecamp import AsyncClient

async with AsyncClient(access_token="...") as client:
    account = client.for_account("12345")

    # All service methods are awaitable
    projects = await account.projects.list()
    todo = await account.todos.get(todo_id=123)

    # Downloads are async too
    result = await account.download_url("https://...")
```

Use `AsyncClient` with `async with` for automatic cleanup, or call `await client.close()` manually.

## Downloads

Download files from Basecamp with authentication and redirect handling:

```python
# Sync
result = account.download_url("https://3.basecampapi.com/.../download/file.pdf")
print(result.filename)        # "file.pdf"
print(result.content_type)    # "application/pdf"
print(result.content_length)  # 12345
with open(result.filename, "wb") as f:
    f.write(result.body)

# Async
result = await account.download_url("https://...")
```

Downloads resolve signed URLs with an authenticated request, then fetch file content via a second unauthenticated request so credentials are never sent to the signed URL. The first request is an API request: it goes through your executor or your `transport=` like any other. The second never goes through an executor, follows no redirect, is never retried and is bounded by `config.timeout`; it runs over your `transport=` when you gave one, otherwise on a client the SDK builds (see [Your Own Transport](#your-own-transport-and-per-call-request-options)).

## Development

```bash
# Install dependencies (from repo root)
cd python && uv sync && cd ..

# Run all checks (tests, types, lint, format, drift)
make py-check

# Run tests only
make py-test

# Type checking
make py-typecheck

# Regenerate services from OpenAPI spec
make py-generate

# Check for service drift
make py-check-drift
```

## License

MIT
