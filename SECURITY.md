# Security Guarantees

This document describes the security invariants maintained by the Basecamp SDK across all seven implementations (Go, TypeScript, Ruby, Swift, Kotlin, Python, Rust).

## Transport Security

### HTTPS Enforcement

All SDK implementations enforce HTTPS for API communication with specific exceptions for local development:

| Context | HTTPS Required | Localhost Exception |
|---------|---------------|---------------------|
| Base URLs | Yes | Yes - for local dev/testing |
| OAuth endpoints | Yes | Yes - for local OAuth testing |

Localhost is defined as: `localhost`, any `*.localhost` subdomain (RFC 6761), `127.0.0.1`, or the IPv6 loopback `::1` (also accepted in its bracketed URL form `[::1]`). Host matching is case-insensitive.

**Rationale**: Base URLs and OAuth endpoints may use localhost during development.

**Webhook payload URLs** are Basecamp's to check, not the SDK's: Basecamp refuses a `payload_url` that is not HTTPS when a webhook is created or updated. Of the SDKs, only Go's hand-written `Webhooks().Create`/`Update` check it first, and only its scheme (no localhost refusal); the rest send it as given.

### Webhook Deliveries

Basecamp does not sign webhook deliveries: they carry no `X-Basecamp-Signature` header, and a webhook has no secret. The HMAC verifiers and receivers the SDKs ship check a signature that only a relay of your own would add, and a receiver given a secret rejects every delivery straight from Basecamp. Authenticate deliveries by an unguessable token in the `payload_url`, checked first; on top of that, treat a delivery's body as a hint to re-read through the API. SPEC.md §15 has the details.

### Credential Protection

#### Cross-Origin Redirect Handling
Authorization headers are automatically stripped when HTTP redirects cross origin boundaries. This prevents credential leakage to third-party hosts.

#### Same-Origin Credential Attachment
The bearer token is attached only to requests targeting the configured base-URL origin (with a localhost carve-out for development and testing). When a caller supplies an absolute URL as the request path, its origin must match the configured base URL or the request is rejected **before any network call is made** — so the credential can never be sent to a foreign host.

This is enforced at two layers:
- **URL-build chokepoint**: the URL builder rejects absolute URLs whose origin differs from the configured base URL.
- **Token-attach backstop**: immediately before the `Authorization` header is added, the request origin is re-checked, so the invariant holds even if a future code path bypasses the URL builder.

The one intentional exception is the authenticated request to the OAuth **authorization endpoint** — by default Launchpad's (`https://launchpad.37signals.com/authorization.json`). Some SDKs let callers override this endpoint, validated as HTTPS (or localhost) before the token is attached. This is the sole sanctioned cross-origin credentialed request, and it complements the redirect Authorization-stripping and same-origin pagination `Link` validation described above.

#### Pagination Security
Link headers from paginated responses are validated for same-origin before following. This prevents:
- SSRF attacks via poisoned Link headers
- Token leakage to attacker-controlled servers

#### Cache Isolation
Cache keys include a hash of the authorization token to isolate cached responses per-credential. This prevents:
- Cross-user cache poisoning
- Stale responses after token refresh

## Response Handling

### Size Limits

| Context | Limit | Purpose |
|---------|-------|---------|
| General responses | 50 MB | Prevent memory exhaustion from large payloads |
| Error bodies | 1 MB | Limit parsing overhead for error responses |
| OAuth token responses | 1 MB | Prevent DoS during authentication |
| Error messages | 500 chars | Prevent information leakage in logs/errors |

### Error Message Truncation

Error messages extracted from API responses are truncated to 500 characters before being included in exceptions. This prevents:
- Sensitive data in error messages from being logged
- Unbounded memory growth from malformed error responses

## Concurrency Safety

All SDK clients are safe for concurrent use after construction. Thread/goroutine safety guarantees:

### Go
- `Client` and `AccountClient` are safe for concurrent use
- `AuthManager` uses mutex protection for all credential operations
- Service accessors are protected by per-AccountClient mutex

### TypeScript
- Service accessors use nullish coalescing for atomic initialization
- Token hash computation uses promise coalescing to prevent duplicate crypto operations
- ETag cache uses Map for thread-safe (single-threaded JS) access

### Ruby
- `OauthTokenProvider` uses mutex for token refresh operations
- The `refresh` method holds mutex during the entire check-and-refresh operation

### Swift
- `BasecampClient` and `AccountClient` are marked `Sendable` for Swift 6 strict concurrency
- All service properties are safe for concurrent access via actor isolation
- Configuration is immutable (`let` properties on `BasecampConfig`)

### Kotlin
- `BasecampClient` is safe for concurrent use from coroutines
- Ktor's `HttpClient` handles connection pooling and thread safety internally
- Configuration is immutable (`val` properties on `BasecampConfig` data class)

### Python
- `Client` and `AccountClient` are safe for concurrent use from threads
- `OAuthTokenProvider` uses `threading.Lock` for token refresh operations
- Service accessors are protected by per-AccountClient `threading.Lock`
- Configuration is immutable (frozen `dataclass`)

### Rust
- `Client` and `AccountClient` are `Clone + Send + Sync` (the inner state is behind an `Arc`), so one client can be shared across tasks
- Token refresh is coalesced under a `tokio::sync::Mutex`, so concurrent 401s trigger one refresh
- Configuration is immutable after `build()`; the builder is consumed and nothing on the client is settable afterwards

**Important**: Do not modify configuration after creating a client. Configuration is captured at construction time.

**Breaking Change (Go)**: `Client.Config()` now returns `Config` by value instead of `*Config` pointer. This prevents post-construction modification but may require code changes if callers expected pointer semantics.

## PKCE Support

Go, TypeScript, Ruby, Kotlin, Python, and Rust SDKs provide helper utilities for OAuth 2.0 PKCE (Proof Key for Code Exchange):

```go
// Go
pkce, err := oauth.GeneratePKCE()
// pkce.Verifier, pkce.Challenge

state, err := oauth.GenerateState()
```

```typescript
// TypeScript
const pkce = await generatePKCE();
// pkce.verifier, pkce.challenge

const state = generateState();
```

```ruby
# Ruby
pkce = Basecamp::Oauth::Pkce.generate
# pkce[:verifier], pkce[:challenge]

state = Basecamp::Oauth::Pkce.generate_state
```

```kotlin
// Kotlin
import com.basecamp.sdk.oauth.generatePkce
import com.basecamp.sdk.oauth.generateState

val pkce = generatePkce()
// pkce.verifier, pkce.challenge

val state = generateState()
```

```python
# Python
from basecamp.oauth import generate_pkce, generate_state

pkce = generate_pkce()
# pkce.verifier, pkce.challenge

state = generate_state()
```

```rust
// Rust
let pkce = basecamp_sdk::oauth::generate_pkce();
// pkce.verifier (a SensitiveString), pkce.challenge

let state = basecamp_sdk::oauth::generate_state();
```

**Security properties**:
- Verifiers are 43 characters (32 random bytes, base64url-encoded)
- Challenges are SHA256 hashes of verifiers (use `code_challenge_method=S256`)
- State parameters are 22 characters (16 random bytes) in Go/TypeScript/Ruby/Kotlin/Rust, 43 characters (32 random bytes) in Python
- All use cryptographically secure random number generators

## Header Redaction

Go, TypeScript, Ruby, Python, and Rust SDKs provide utilities to safely log HTTP requests without exposing credentials:

```go
// Go
safeHeaders := basecamp.RedactHeaders(req.Header)
logger.Info("request", "headers", safeHeaders)
```

```typescript
// TypeScript
const safeHeaders = redactHeaders(response.headers);
console.log("Response headers:", safeHeaders);
```

```ruby
# Ruby
safe = Basecamp::Security.redact_headers(headers)
logger.info("Headers: #{safe}")
```

```python
# Python (internal helper — not part of public API)
from basecamp._security import redact_headers

safe = redact_headers(headers)
print(f"Headers: {safe}")
```

```rust
// Rust
let safe = basecamp_sdk::security::redact_headers(response.headers());
tracing::info!(?safe, "response headers");
```

**Redacted headers**: `Authorization`, `Cookie`, `Set-Cookie`, `X-CSRF-Token`

## Retry Behavior

Retry eligibility is decided per *operation*, not per HTTP method. `behavior-model.json` classifies
all `339` operations: the 160 GETs are retryable by method, and 122 mutations are flagged <!-- @operation-count -->
`idempotent: true` — all 66 PUTs, all 38 DELETEs, and 18 POSTs (`CompleteTodo`, `PauseQuestion`,
`SubscribeToCardColumn`, `Subscribe`, `EnableCardColumnOnHold`, `CreateBookmark`, `PrioritizeAssignment`,
`SpotlightRecording`, `RecordProjectVisit`, `CreateBubbleUp`, `EnableProjectClients`, `EnableMyNotifications`, `CreateStreamTicket`, `CompleteSubtask`,
`CreateEmbed`, `MarkReadableUnread`, `StarBucket`, `AssignCard`). The other 57 POSTs are attempted exactly once. SPEC.md §7 specifies the
three-gate algorithm and the per-SDK divergences.

- **Reads (GET)**: retried with exponential backoff on 429/503 in every SDK. (HEAD is idempotent by method too, but Ruby's transport gates on `method == :get` specifically, so a HEAD would not retry there. The API surface has no HEAD operations today, so this is theoretical.)
- **Naturally-idempotent mutations (PUT/DELETE) and the 18 flagged POSTs**: *are* retried on 429/503
  by Go (generated operation path), Python, TypeScript, Kotlin, Swift, and Rust. Retrying these cannot
  duplicate a resource, which is why the gate is idempotency rather than "is it a mutation".
  Two operations narrow their own set to `retry_on: [503]`, because their 429 is a verdict rather
  than throttling: `UpdateProjectClientAccess` (the account seat limit) and `CreateEmbed` (new
  embeds refused for the rest of the hour). That 429 surfaces on the first attempt in every SDK
  (SPEC.md §7 Gate 3).
  **Ruby is the sole exception** — its transport retries GET only.
  Go's separate hand-written `pkg/basecamp` HTTP helper is also GET-only.
- **Non-idempotent POSTs**: never retried on 429/503 or network failure, in any SDK — a retry could create a duplicate resource. This does **not** mean such a POST is always attempted exactly once: a 401 that triggers a successful token refresh replays the request once regardless of idempotency, in Ruby and both Python transports (see the 401 table below). Ruby's **raw upload** path (`post_raw`/`put_raw` through `single_request_raw`, for attachments, campfire uploads and the direct upload's PUT) follows the same rule and goes further: it never retries on 429/503 or network failure, even for the idempotent PUT, and replays only once after a refreshed 401, reopening the body from its first byte.
- **Retry-After headers**: respected for 429 responses.

### 401 handling is not uniform

Reactive token refresh — refresh on a 401, then retry the request once — exists in only four
transports. Everywhere else the 401 is surfaced to the caller:

| SDK | 401 behavior |
|-----|--------------|
| Go — hand-written `pkg/basecamp` | The raw `Get`/`Post`/`Put`/`Delete` methods, with no executor set, refresh via `AuthManager` and retry once (`client.go`); a `NewDefaultExecutor` whose token provider is an `AuthManager` refreshes and replays once (`executor.go`), for every call it carries. A typed service's request (`account.Todos().Get`, ..., and the first page of a list) on the default transport does **not** refresh on a 401: it relies on `AuthManager`'s proactive refresh, 5 minutes before expiry, and returns the 401 as an `auth` `*Error`. A list's later pages are fetched by the raw GET path (`followPagination`), so a 401 there refreshes and retries once |
| Go — generated `pkg/generated` operations | **No reactive refresh.** `AuthTransport` obtains a token proactively per request via `TokenProvider.AccessToken`. A 401 is **not** returned as an error by the `*WithResponse` variants: they populate `response.JSON401` and return `(response, nil)`, so a caller checking only `err` would read the request as successful. Check `JSON401` (or the status code) explicitly. The `ParseHTTPError` helper is what maps a 401 to `AuthError` |
| Ruby | Refresh, then a single retry (`http.rb`), on the raw upload path (`single_request_raw`, used by `post_raw`/`put_raw`) as well; the replay reopens the body from its first byte |
| Python (sync **and** async) | Refresh, then a single retry (`_http.py`, `_async_http.py`) |
| Rust | Refresh, then a single replay, when the token provider is refreshable (`RefreshableTokenProvider`); the replay spends an attempt and is skipped when the attempt budget is exhausted |
| TypeScript | No refresh. Generated **service wrappers** convert a 401 into a thrown `BasecampError`; the **raw client** does not — `BasecampClient` extends `RawClient`, so `client.GET(...)` resolves with `{ data: undefined, error }` and never throws. A caller using the raw API with `try`/`catch` alone will miss authentication failures |
| Kotlin | No refresh; raised as `BasecampException.Auth` |
| Swift | No refresh; raised as `BasecampError.auth`. The transport re-runs its auth strategy before each *retry*, but 401 is not a retryable status, so that path is never reached for a 401 |

If you use TypeScript, Kotlin, or Swift, supply a token provider that refreshes proactively, or
handle the 401 and retry at the application layer.

## Reporting Security Issues

If you discover a security vulnerability, please report it through [Basecamp's security page](https://basecamp.com/about/policies/security) or email **security@basecamp.com** rather than opening a public issue. You can also use [GitHub Security Advisories](https://github.com/basecamp/basecamp-sdk/security/advisories) to report privately.
