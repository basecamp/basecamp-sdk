$version: "2"

namespace basecamp.traits

use smithy.api#documentation
use smithy.api#trait
use smithy.openapi#specificationExtension

// ============================================================================
// Bridge Traits - These emit x-basecamp-* extensions to OpenAPI
// ============================================================================

/// Retry semantics for Basecamp API operations.
/// Emits x-basecamp-retry extension to OpenAPI for SDK code generators.
@trait(selector: "operation")
@specificationExtension(as: "x-basecamp-retry")
structure basecampRetry {
    /// Maximum number of retry attempts (default: 3)
    maxAttempts: Integer

    /// Base delay in milliseconds between retries (default: 1000)
    baseDelayMs: Integer

    /// Backoff strategy: "exponential" | "linear" | "constant"
    backoff: String

    /// HTTP status codes that trigger a retry (e.g., [429, 503])
    retryOn: RetryStatusCodes
}

list RetryStatusCodes {
    member: Integer
}

/// Pagination semantics for Basecamp list operations.
/// Emits x-basecamp-pagination extension to OpenAPI for SDK code generators.
@trait(selector: "operation")
@specificationExtension(as: "x-basecamp-pagination")
structure basecampPagination {
    /// Pagination style, and only the two the generators implement:
    ///
    /// "link"   — RFC 5988 `Link: rel="next"`. The generated method follows the
    ///            chain and flattens the walk into one array.
    /// "cursor" — one call answers one page, which carries its own opaque
    ///            position. Never walked: flattening would swallow every
    ///            position, and a position is the only thing a consumer can
    ///            resume from.
    ///
    /// The six service generators reject any other value rather than reading it
    /// as "not paginated", which would silently ship a method that never walks.
    /// The metadata emitters and the behavior model copy `style` through
    /// unvalidated, so a bad value reaches those artifacts before a service
    /// generator refuses it — the refusal is a build gate, not a schema
    /// constraint.
    ///
    /// Go reads this trait nowhere: its list wrappers are hand-written and call
    /// `followPagination` by hand, so no generator enforces the style there
    /// either way. A cursor operation's Go wrapper must not follow the walk, and
    /// the only thing that says so is conformance: each cursor lane's fixture
    /// serves a relative `Link: rel="next"` header and asserts a single request,
    /// so a Go wrapper that started following the Link walk (`followPagination`)
    /// fails `make conformance` on the request count. A wrapper that chased the
    /// body's absolute `next` instead would be refused as cross-origin by the
    /// client, whose base URL is the runner's loopback mock, and fail on the
    /// resulting error — unless it
    /// swallowed that error, which is the one walker this fixture misses. (The
    /// generated SDKs are caught by the same cases or at their runner's compile,
    /// except Rust, whose link-style method fetches one page and so passes them;
    /// Rust's route-table test pins the style instead.) A new cursor operation owes the
    /// same fixture, or its Go wrapper is back to discipline alone.
    ///
    /// A third value, "page", was documented here for years and no generator
    /// ever read it. That is not the same as page-number paging being
    /// unimplemented: `page` is a real query parameter across the SDKs (SPEC
    /// "The `page` Query Parameter"), reached without this trait. What never
    /// existed was a pagination *style* by that name, so the word was removed
    /// rather than left as a promise. Add it back with a generator that reads
    /// it, not before.
    style: String

    /// Name of the response header containing total count
    totalCountHeader: String

    /// Maximum items per page (server default)
    maxPageSize: Integer

    /// Key within the response object containing the paginated array.
    /// When present, the response is a wrapper object (not a bare array)
    /// and the paginated items live under this key.
    ///
    /// Only the link style reads it to unwrap. Every service generator
    /// withholds it for "cursor", whose public return type must stay the whole
    /// envelope — position and continuation included — rather than the items
    /// under the key. On a cursor operation it is catalogue only: it names the
    /// page's member for a reader and for the catalogues that carry it (the
    /// Rust route table, the TypeScript metadata), and unwraps nothing.
    key: String
}

/// Idempotency semantics for Basecamp write operations.
/// Emits x-basecamp-idempotent extension to OpenAPI for SDK code generators.
@trait(selector: "operation")
@specificationExtension(as: "x-basecamp-idempotent")
structure basecampIdempotent {
    /// Whether the operation supports client-provided idempotency keys
    keySupported: Boolean

    /// Header name for idempotency key (if supported)
    keyHeader: String

    /// Whether the operation is naturally idempotent (same input = same result)
    natural: Boolean
}

/// Write semantics for Basecamp mutation operations.
/// Declares how the server interprets the request body on write:
/// mode "replace" means the request is the new complete representation
/// of the resource. When clearsOmitted is true, any writable field
/// omitted from the request is cleared server-side.
/// Emits x-basecamp-write-semantics extension to OpenAPI for SDK code generators.
@trait(selector: "operation")
@specificationExtension(as: "x-basecamp-write-semantics")
structure basecampWriteSemantics {
    /// Write mode: "replace" (request body is the full representation)
    @required
    mode: String

    /// Whether fields omitted from the request are cleared server-side
    clearsOmitted: Boolean

    /// Wire field names the server carves out of the replacement: it preserves
    /// their current values when the request does not address them, and applies
    /// them normally when it does. Only meaningful alongside
    /// mode "replace" + clearsOmitted true, which state the default.
    ///
    /// A carve-out is not a merge. `clearsOmitted: true` still holds for every
    /// field not named here, which is what keeps the operation a `Replace*`
    /// (SPEC section 18, "Replace-Semantic Operation Naming"). The carve-out set
    /// is limited to fields a client could not safely resend from a read-back —
    /// write-only, system-managed, or colliding with a differently-meaning
    /// response key — because a field a client *can* round-trip needs no
    /// server-side guard.
    ///
    /// Names are the JSON wire spellings a caller sends, not SDK member names,
    /// so a merge-safe composite can test caller-addressedness against the
    /// same vocabulary it serializes.
    preservedOnOmission: PreservedOnOmissionFields
}

/// Wire field names carved out of a replace, in the spelling the request uses.
list PreservedOnOmissionFields {
    member: String
}

/// Multipart file upload semantics for Basecamp API operations.
/// Emits x-basecamp-multipart extension to OpenAPI for SDK code generators.
/// The Smithy→OpenAPI mapper rewrites the request body from octet-stream
/// to multipart/form-data with the specified field name.
@trait(selector: "operation")
@specificationExtension(as: "x-basecamp-multipart")
structure basecampMultipart {
    /// The form field name for the file (e.g., "logo")
    @required
    field: String
}

/// Marks members containing sensitive data that should not be logged.
/// Emits x-basecamp-sensitive extension to OpenAPI for SDK code generators.
@trait(selector: "structure > member")
@specificationExtension(as: "x-basecamp-sensitive")
structure basecampSensitive {
    /// Category of sensitive data: "pii", "credential", "financial", "health"
    category: String

    /// Whether the value should be redacted in logs (default: true)
    redact: Boolean
}

/// Marks a URL member whose value must be fetched through the configured
/// API host with the SDK's Bearer credential; the API host 302s to a
/// short-lived signed URL that the consumer follows without auth.
///
/// Contract for consumers (SDKs and hand-rolled helpers):
///   1. Rewrite the URL's scheme + host to the configured API base URL,
///      preserving path, query, and fragment.
///   2. Issue an authenticated GET (Bearer credential + SDK User-Agent)
///      with auto-redirect disabled so the 3xx is captured.
///   3. On 301/302/303/307/308, read Location, close the first body,
///      and GET the resolved URL with a bare transport — no auth
///      headers, no logging middleware. The signature is the credential.
///   4. On direct 2xx, stream the first response body as-is.
///   5. Tests that exercise the download flow MUST assert that BOTH
///      hops fired with the correct auth: capture each request's
///      Authorization header and check Bearer on the metadata fetch
///      and authenticated download hop, none on the signed hop.
///      "No assertion fired" and "assertion fired and passed" are
///      indistinguishable otherwise — both masked the bug behind PR
///      #278. The host of the URL stubbed in metadata may either
///      match the configured API base (mirrors what real fixtures
///      return — e.g. `/{accountId}/blobs/{blob}/download/{filename}`
///      for Upload, `/{accountId}/buckets/{bucketId}/uploads/{id}/download/{filename}`
///      for CampfireLineAttachment) or use a different host like
///      `storage.3.basecamp.com/...` to make the SDK's host-rewrite
///      step visible (the convention in primitive tests like Go's
///      `download_test.go`). Either is acceptable; the auth-hop
///      assertions are what enforce the contract. Schema-shape-only
///      tests (unmarshaling assertions that set `download_url`
///      without exercising transport) are exempt but should still
///      use an API-host-shaped URL for clarity.
///
/// The two-hop flow is not automatically retried end-to-end: streaming
/// body ownership passes to the caller after hop 2, so a retry would
/// double-consume. The authenticated first hop may be retried internally
/// per the SDK's standard retry policy (see PR #278 in the Go SDK).
///
/// This trait does NOT apply to pagination `Link: rel=next` URLs,
/// which are fetched as same-origin authed GETs without a redirect
/// step (see Go `Client.followPagination` in `client.go`).
///
/// Every SDK implements hops 1–4 in a language-native primitive;
/// external (cross-package/application-level) consumers MUST call the
/// public client method, not the raw HTTP client. References: Go
/// `AccountClient.DownloadURL`, TypeScript `BasecampClient.downloadURL`
/// (backed by `createDownloadURL`), Python `AccountClient.download_url`
/// / `AsyncAccountClient.download_url` (backed by `download_sync` /
/// `download_async`), Ruby `AccountClient#download_url`, Swift
/// `AccountClient.downloadURL`, Kotlin `AccountClient.downloadURL`.
///
/// SDK-internal service code (e.g., Go service methods that already
/// own an `OperationInfo` lifecycle, like `UploadsService.Download`)
/// MUST call the internal two-hop helper directly (Go:
/// `Client.fetchAPIDownload`) rather than the public primitive —
/// otherwise the public primitive's own `OnOperationStart`/`OnOperationEnd`
/// fires nested inside the caller's, creating a double-logged request.
///
/// Emits x-basecamp-auth-routable-url extension to OpenAPI for SDK code generators.
@trait(selector: "structure > member")
@specificationExtension(as: "x-basecamp-auth-routable-url")
structure basecampAuthRoutableUrl {}

/// Marks a request member of a partial update that the caller can clear.
///
/// The operation merges: omitting the member leaves the stored value
/// unchanged, and sending an explicit empty value (`""`) clears it, which
/// BC3 casts to nil. An explicit `null` is never sent (SPEC.md §18 body
/// compaction). A generator whose type for the member cannot spell `""`
/// (a typed date, for one) must give it a type that can say all three:
/// leave, set, clear.
///
/// Emits x-basecamp-clearable extension to OpenAPI for SDK code generators.
@trait(selector: "structure > member")
@specificationExtension(as: "x-basecamp-clearable")
structure basecampClearable {}

// ============================================================================
// Legacy Traits - Keep for backward compatibility (not emitted to OpenAPI)
// ============================================================================

@trait(selector: "operation")
@documentation("Pagination semantics for BasecampJson protocol (legacy)")
@deprecated(message: "Use basecampPagination instead for OpenAPI bridge support")
structure pagination {
    @documentation("Pagination style. Deprecated and read by nothing; basecampPagination's `style` is the live vocabulary.")
    style: String
}

@trait(selector: "operation")
@documentation("Retry semantics for BasecampJson protocol (legacy)")
@deprecated(message: "Use basecampRetry instead for OpenAPI bridge support")
structure retry {
    @documentation("max retries, base delay, and backoff formula")
    max: Integer
    base_delay_seconds: Integer
    backoff: String
}

@trait(selector: "operation")
@documentation("Idempotency semantics for BasecampJson protocol (legacy)")
@deprecated(message: "Use basecampIdempotent instead for OpenAPI bridge support")
structure idempotency {
    @documentation("Whether idempotency keys are supported")
    supported: Boolean
}

// ============================================================================
// Wire formats and open enums - read by the custom OpenAPI mapper in
// spec/smithy-bare-arrays (WireFormatSchemaMapper), not by specificationExtension
// ============================================================================

/// The format a string carries on the wire, for the strings Smithy has no shape
/// for. The mapper projects it onto the OpenAPI schema of every member that
/// targets the string:
///
/// "date"              -> `format: date` (RFC 3339 full-date, `2026-12-03`).
/// "date-time"         -> `format: date-time` (RFC 3339 date-time; BC3 sends
///                        milliseconds and a `Z` or numeric offset).
/// "date-or-date-time" -> no `format`, and `x-basecamp-date-or-date-time: true`.
///                        BC3 renders `starts_at_date_or_time` for a schedule
///                        entry: a bare date for an all-day entry, a timestamp
///                        otherwise. Neither format describes that, and a
///                        `oneOf` of the two cannot either: JSON Schema treats
///                        `format` as an annotation by default, so a date string
///                        satisfies both branches and fails `oneOf`. A plain
///                        string is what every generator can read; the extension
///                        tells ours to keep the value verbatim behind a type that
///                        can say which form it holds (SPEC.md §10).
///
/// Smithy's own `timestamp` shape is not used for "date-time": it has no
/// date-only twin and no either-or form, and one trait read in one place keeps
/// the three formats from being projected three different ways.
@trait(selector: "string")
enum wireFormat {
    DATE = "date"
    DATE_TIME = "date-time"
    DATE_OR_DATE_TIME = "date-or-date-time"
}
