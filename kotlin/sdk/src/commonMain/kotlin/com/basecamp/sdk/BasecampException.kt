package com.basecamp.sdk

import kotlinx.serialization.SerializationException

/**
 * Sealed class hierarchy for Basecamp API errors.
 *
 * Enables exhaustive `when` matching for error handling:
 * ```kotlin
 * try {
 *     account.todos.get(todoId)
 * } catch (e: BasecampException) {
 *     when (e) {
 *         is BasecampException.Auth -> println("Token expired")
 *         is BasecampException.NotFound -> println("Not found")
 *         is BasecampException.RateLimit -> println("Retry in ${e.retryAfterSeconds}s")
 *         is BasecampException.Forbidden -> println("Access denied")
 *         is BasecampException.Validation -> println("Invalid input: ${e.message}")
 *         is BasecampException.Network -> println("Network error")
 *         is BasecampException.Api -> println("Server error: ${e.httpStatus}")
 *         is BasecampException.Usage -> println("Bad arguments: ${e.message}")
 *         is BasecampException.Ambiguous -> println("Ambiguous: ${e.message}")
 *         is BasecampException.DiscoverySelection -> println("OAuth discovery: ${e.reason}")
 *         is BasecampException.DeviceFlow -> println("Device flow: ${e.reason}")
 *         is BasecampException.CacheMiss -> println("Nothing cached")
 *     }
 * }
 * ```
 */
sealed class BasecampException(
    message: String,
    /** Error category code matching the Go/TS/Ruby SDKs. */
    val code: String,
    /** User-friendly hint for resolving the error. */
    val hint: String? = null,
    /** HTTP status code that caused the error, if applicable. */
    val httpStatus: Int? = null,
    /** Whether the operation can be retried. */
    val retryable: Boolean = false,
    /** Request ID from the server for debugging. */
    val requestId: String? = null,
    cause: Throwable? = null,
    /**
     * Seconds the response's `Retry-After` named, parsed per SPEC §6. Carried
     * by [RateLimit] and [Api] — every status a retry loop reaches, and every
     * 5xx — and null on the other shapes, whose constructors have no slot for
     * it (SPEC §6 records that as a conflict with its every-status rule). Also
     * null when the header was absent, malformed or already past.
     */
    open val retryAfterSeconds: Int? = null,
) : Exception(message, cause) {

    /** Exit code for CLI applications (matches Go/TS/Ruby SDKs). */
    val exitCode: Int get() = exitCodeFor(code)

    /**
     * The `Idempotency-Key` the failed request sent, when it was a POST of a
     * create that carries one (SPEC.md §13 "Idempotency Keys", "The key on an
     * ambiguous failure"); null on every other request. Within the server's
     * window, resending the create with this value as its `Idempotency-Key`
     * header cannot create it twice on a server that honours keys.
     */
    var idempotencyKey: String? = null
        internal set

    /**
     * Authentication error — a 401, or an OAuth token endpoint refusing a
     * grant or client by error code on another status (SPEC §16 "Token
     * Endpoint Error Classification"), which carries that status.
     */
    class Auth : BasecampException {
        constructor(
            message: String = "Authentication required",
            hint: String? = "Check your access token or refresh it if expired",
            requestId: String? = null,
            cause: Throwable? = null,
        ) : super(message, CODE_AUTH, hint, 401, false, requestId, cause)

        /**
         * A token endpoint refusal, carrying the status it arrived with; or a
         * credential refused before it was sent, which has none (null).
         */
        internal constructor(message: String, hint: String?, httpStatus: Int?) :
            super(message, CODE_AUTH, hint, httpStatus, false, null, null)
    }

    /** Forbidden error (403). */
    class Forbidden(
        message: String = "Access denied",
        hint: String? = "You do not have permission to access this resource",
        requestId: String? = null,
        cause: Throwable? = null,
    ) : BasecampException(message, CODE_FORBIDDEN, hint, 403, false, requestId, cause)

    /** Not found error (404). */
    class NotFound(
        message: String = "Resource not found",
        hint: String? = null,
        requestId: String? = null,
        cause: Throwable? = null,
    ) : BasecampException(message, CODE_NOT_FOUND, hint, 404, false, requestId, cause)

    /** Rate limit error (429). Retryable with optional Retry-After. */
    class RateLimit(
        /** Number of seconds to wait before retrying, from the Retry-After header. */
        override val retryAfterSeconds: Int? = null,
        message: String = "Rate limit exceeded",
        hint: String? = retryAfterSeconds?.let { "Retry after $it seconds" } ?: "Please slow down requests",
        requestId: String? = null,
        cause: Throwable? = null,
    ) : BasecampException(message, CODE_RATE_LIMIT, hint, 429, true, requestId, cause, retryAfterSeconds)

    /**
     * Network error (connection failures, DNS, timeout). Retryable, except a
     * create's lost answer (SPEC.md §13 "Idempotency Keys"): resent blind, it
     * can create twice, so it is resent only under its [idempotencyKey].
     */
    class Network internal constructor(
        message: String,
        hint: String?,
        cause: Throwable?,
        retryable: Boolean,
    ) : BasecampException(message, CODE_NETWORK, hint, null, retryable, null, cause) {
        // @JvmOverloads keeps the no-argument constructor Java callers had
        // when this was the primary constructor, every parameter defaulted.
        @kotlin.jvm.JvmOverloads
        constructor(
            message: String = "Network error",
            hint: String? = "Check your network connection",
            cause: Throwable? = null,
        ) : this(message, hint, cause, true)
    }

    /**
     * Generic API error (5xx or unexpected status codes).
     *
     * [httpStatus] is nullable because not every API error has one. A composite
     * (SPEC §18) can fail on a *successful* response whose body is malformed —
     * the transport returned 2xx, so no status describes the failure. SPEC §6
     * sanctions that shape as a statusless, non-retryable `api_error`; passing a
     * placeholder like `0` would claim an HTTP status that never existed.
     */
    class Api private constructor(
        message: String,
        httpStatus: Int?,
        hint: String?,
        retryable: Boolean,
        requestId: String?,
        cause: Throwable?,
        /**
         * The response decoder's own refusal, set on exactly two things: the
         * exception [com.basecamp.sdk.services.BaseService] raises for a
         * malformed 2xx body, and the SPEC §18 composites' restatement of that
         * same failure with their own escape hatch attached. Null on every
         * other [Api].
         *
         * The SPEC §18 composites re-hint a decode failure of the GET they
         * issue, so what they have to answer is "did this come out of the
         * *response decoder*". `cause is SerializationException` reads like an
         * answer and is not one: `BasecampHttpClient` propagates an
         * already-classified [BasecampException] from the auth strategy
         * untouched, so a token provider that classifies its own JSON failure
         * as `Api(cause = SerializationException(...))` matches that test and
         * gets relabelled a malformed response body — for a request that was
         * never sent (#730).
         *
         * Presence is the discriminator. The only constructor that sets this
         * slot is private, reached through the internal [Companion.malformedBody]
         * factory — which the decoder wrapper and those composites are the only
         * callers of — so no caller outside this module reaches it by writing
         * the natural thing. The value is the [SerializationException] the
         * decoder threw, which is what the composites were reaching into [cause]
         * for.
         *
         * That is an accident guarantee and not an unforgeable one — see
         * [Companion.malformedBody] for what it does and does not stop.
         *
         * **Readable everywhere, settable in one place.** The guarantee above is
         * a property of the *producer*, not of who can look: the constructor
         * that fills this slot is private and the factory that reaches it is
         * internal, so widening the getter takes nothing away. It has to be
         * public. The Kotlin conformance runner asks this same question and
         * `:conformance` is a separate Gradle module, so `internal` is invisible
         * to it — it read `cause is SerializationException` instead and carried
         * the #730 misread one module over until #750. `@PublishedApi internal`
         * does not help: it lifts an internal declaration into the ABI for
         * public inline functions *of the same module* and still cannot be
         * named from another module's source. Swift's `BasecampError`
         * `decodeFailure` is public for the same reason and answers the same
         * question (#750).
         *
         * [cause] still carries the same exception it always did, and a
         * [kotlinx.serialization.MissingFieldException] there still reports its
         * `missingFields`. It is not the discriminator: reading it as one is
         * exactly the #730 bug.
         */
        val decodeFailure: SerializationException?,
        retryAfterSeconds: Int? = null,
    ) : BasecampException(message, CODE_API, hint, httpStatus, retryable, requestId, cause, retryAfterSeconds) {

        constructor(
            message: String,
            httpStatus: Int? = null,
            hint: String? = null,
            retryable: Boolean = httpStatus != null && httpStatus in 500..599,
            requestId: String? = null,
            cause: Throwable? = null,
        ) : this(message, httpStatus, hint, retryable, requestId, cause, decodeFailure = null, retryAfterSeconds = null)

        /**
         * The six-argument constructor above is #751's and keeps its JVM
         * descriptor byte-identical for compiled and Java callers; this
         * overload carries the response's Retry-After. [retryAfterSeconds]
         * has no default on purpose — a defaulted seventh parameter on the
         * constructor above would have replaced that descriptor, and a second
         * fully-defaulted overload would make every short call ambiguous — so
         * Kotlin callers name it and Java callers pass all seven.
         */
        constructor(
            message: String,
            httpStatus: Int? = null,
            hint: String? = null,
            retryable: Boolean = httpStatus != null && httpStatus in 500..599,
            requestId: String? = null,
            cause: Throwable? = null,
            retryAfterSeconds: Int?,
        ) : this(message, httpStatus, hint, retryable, requestId, cause, decodeFailure = null, retryAfterSeconds = retryAfterSeconds)

        internal companion object {
            /**
             * The SPEC §6 malformed-2xx-body shape, and the only producer of
             * [decodeFailure]. Statusless because the request succeeded, so no
             * HTTP status describes the failure, and non-retryable because
             * re-requesting cannot repair a malformed body — neither is a
             * caller's to vary, which is why they are fixed here rather than
             * passed.
             *
             * [hint] is passed, because the §18 composites restate this failure
             * with their own escape hatch attached and the restatement is still
             * the same malformed body. Restating it through the public
             * constructor would have dropped the marker, which reads as "this
             * was not a decode failure after all" to everything downstream —
             * the conformance runner included, where it means "a mock body that
             * needs repairing" is reported as an ordinary `api_error` instead
             * (#750).
             *
             * A factory and not a constructor, because `internal` does not
             * survive the JVM boundary for `<init>`: constructors cannot be
             * name-mangled, so an internal *constructor* is emitted public and
             * Java sees `Api(String, SerializationException)`. That would be the
             * shortest overload Java is offered — Kotlin default arguments do
             * not exist for Java callers, which see only the full-arity public
             * constructor — so a Java-authored `AuthStrategy` writing the
             * natural `new Api(message, decodeError)` would set this slot and
             * bring back the exact bug the slot exists to kill. Internal
             * *functions* are name-mangled (`malformedBody$…`), so this one is
             * not what a Java caller reaches for. `ApiConstructorSurfaceTest`
             * holds both halves of that on the JVM target.
             *
             * **What this does not claim.** A mangled name is still a legal Java
             * identifier, so Java source CAN call
             * `Api.Companion.malformedBody$…` on purpose and set the marker.
             * That is left open deliberately. The failure being prevented is an
             * accident — picking the convenient overload — and the deliberate
             * case buys its author nothing: the same `AuthStrategy` can already
             * throw, through the *public* constructor, an `Api` carrying the
             * composite's own message and hint verbatim, for an identical
             * user-visible outcome. Hiding this factory behind a synthetic
             * bridge would close a path whose equivalent stays one line away,
             * which is armour, not a guarantee.
             */
            internal fun malformedBody(
                message: String,
                hint: String? = null,
                decodeFailure: SerializationException,
            ): Api = Api(
                message,
                httpStatus = null,
                hint = hint,
                retryable = false,
                requestId = null,
                cause = decodeFailure,
                decodeFailure = decodeFailure,
            )
        }
    }

    /** Validation error (400, 422). */
    open class Validation(
        message: String,
        hint: String? = null,
        httpStatus: Int = 422,
        requestId: String? = null,
        /**
         * Field-keyed validation messages from a 400/422 body — either
         * `{"errors": {"field": ["msg", ...]}}`, the Rails RecordInvalid
         * rendering, or the same map with no wrapper at all
         * (`{"field": ["msg", ...]}`), which some controllers emit. Null for
         * every other error shape. The flattened form is
         * also folded into the message; this slot preserves the raw,
         * untruncated per-field messages.
         */
        val fieldErrors: Map<String, List<String>>? = null,
    ) : BasecampException(message, CODE_VALIDATION, hint, httpStatus, false, requestId)

    /** A template copy requires confirmation before granting project access. */
    class PeopleConfirmationRequired(
        message: String,
        /** The people who need destination-project access. */
        val people: List<com.basecamp.sdk.generated.models.TemplateLibraryConfirmationPerson>,
        hint: String? = null,
        requestId: String? = null,
        fieldErrors: Map<String, List<String>>? = null,
    ) : Validation(message, hint, 422, requestId, fieldErrors)

    /**
     * An update carried the `contentVersion` of a read, and the message,
     * document or comment has been edited since (409, BC3 #15108, #15264).
     * Nothing was saved.
     *
     * Read the record again, reapply the change to what is there now, and send
     * that read's version. Do not resend the same update with [contentVersion]:
     * that overwrites the edit the conflict protected.
     */
    class ContentVersionConflict(
        message: String,
        /** The version Basecamp holds now. */
        val contentVersion: String,
        hint: String? = null,
        requestId: String? = null,
        retryAfterSeconds: Int? = null,
    ) : BasecampException(message, CODE_API, hint, 409, false, requestId, retryAfterSeconds = retryAfterSeconds)

    /**
     * An account limit blocks the request (507) — file storage exhausted, or a
     * webhook ceiling reached.
     *
     * Never retryable: no amount of backoff frees storage or raises a plan
     * limit. Distinct from [Api] for exactly that reason, since a 507 would
     * otherwise land there as a retryable 5xx.
     */
    class LimitExceeded(
        message: String = "Account limit reached",
        hint: String? = null,
        requestId: String? = null,
    ) : BasecampException(message, CODE_LIMIT_EXCEEDED, hint, 507, false, requestId)

    /**
     * A [CachePolicy.CacheOnly] read found nothing usable stored (SPEC.md §6,
     * §13): no entry, an app executor's [ExecutorException.CacheMiss], or a 504
     * answering a request that carried `Cache-Control: only-if-cached` (then
     * [httpStatus] is 504). The analogue of the 504 RFC 9111 prescribes for
     * `only-if-cached`. Never retryable: retrying cache-only reads the same store.
     */
    class CacheMiss : BasecampException {
        constructor(
            message: String = "Nothing is stored for this read, and its cache policy is cacheOnly",
            hint: String? = "Read it with CachePolicy.Default or NetworkOnly to fetch it",
        ) : super(message, CODE_CACHE_MISS, hint, null, false)

        /** A miss that arrived as a status (a 504 answering `only-if-cached`) or from an executor. */
        constructor(
            message: String,
            hint: String?,
            httpStatus: Int?,
            requestId: String? = null,
            cause: Throwable? = null,
        ) : super(message, CODE_CACHE_MISS, hint, httpStatus, false, requestId, cause)
    }

    /** Ambiguous match error (multiple resources match a name/identifier). */
    class Ambiguous(
        /** The type of resource that was ambiguous. */
        val resource: String,
        /** The matching resources. */
        val matches: List<String> = emptyList(),
        hint: String? = if (matches.isNotEmpty() && matches.size <= 5)
            "Did you mean: ${matches.joinToString(", ")}" else "Be more specific",
    ) : BasecampException("Ambiguous $resource", CODE_AMBIGUOUS, hint)

    /** Usage error (bad arguments, configuration errors). */
    class Usage(
        message: String,
        hint: String? = null,
    ) : BasecampException(message, CODE_USAGE, hint)

    /**
     * A `RecordingsService.summarize` failure that is the composite's OWN
     * identity rather than one of its constituent reads' (SPEC.md §18,
     * Appendix F "Recording Summaries and Mention Helpers").
     *
     * [reason] carries the typed token, and is the property to match on rather
     * than parsing the message. It is NOT this exception's [code] — see the
     * derivation table below:
     *
     * - [RECORDING_NO_TYPE] — an event type that names no recording type
     *   (`boost.created`, whose recording is the boost's target and whose type
     *   the feed row does not carry). Raised before any request.
     * - [RECORDING_UNKNOWN_TYPE] — neither the event type nor the recording type
     *   names a type in the routing table. Raised before any request.
     * - [RECORDING_UNRESOLVED] — a chat line was found under NONE of the
     *   Campfires the caller can currently see in its bucket. Distinct from a
     *   failed read (any non-404 answer is raised as itself) and from
     *   [CAMPFIRE_DISCOVERY_INCOMPLETE]: every candidate answered 404. It is not
     *   distinct from lost visibility — BC3 answers 404 for a Campfire the
     *   caller may not see, too — so a consumer marks the record blocked and
     *   retries on its own schedule; [staleCampfireIds] reports the cached
     *   candidates the refreshed sources no longer list, which is how visibility
     *   change shows itself.
     * - [CAMPFIRE_DISCOVERY_INCOMPLETE] — discovery could not be carried to a
     *   conclusion (the listing overflowed its cap, or the bucket has more
     *   visible Campfires than the candidate budget). Nothing left unsearched is
     *   ever reported absent.
     * - [RECORDING_BUCKET_MISMATCH] — the recording the read returned lives in a
     *   different bucket from the one the pointer named.
     *
     * [reason] is the identity to branch on; the parent [code] (and so
     * [exitCode]) is DERIVED from it, exactly as [DeviceFlow] and
     * [DiscoverySelection] derive theirs. SPEC §6's code table is a CLOSED
     * taxonomy of HTTP-shaped outcomes, so none of these tokens can be a member
     * of it — putting one in that slot would let a fixture satisfy a canonical
     * `errorCode` with a composite identity, and would hand a caller switching
     * on [code] a value the taxonomy does not contain.
     *
     * | reason                          | code        | why |
     * |---------------------------------|-------------|-----|
     * | `no_recording_type`             | `usage`     | refused from the caller's own arguments, before any request |
     * | `unknown_recording_type`        | `usage`     | same |
     * | `bucket_mismatch`               | `usage`     | the read FOUND the recording, in another bucket — nothing is absent, so not `not_found`; the caller's pointer is what failed (card 41) |
     * | `recording_unresolved`          | `not_found` | every visible candidate answered 404 |
     * | `campfire_discovery_incomplete` | `usage`     | see below |
     *
     * The last row is the one that did not fit cleanly, and the ports did not
     * reach it together: this one said `usage` while Python, Ruby, Rust and
     * TypeScript said `api_error`, so the same condition exited 1 from one SDK
     * and 7 from another. Card 40 settled it as `usage`, non-retryable, for
     * every SDK, and the shared conformance fixture now pins the code as well
     * as the identity so the next port cannot diverge silently:
     * https://app.basecamp.com/2914079/buckets/48699913/card_tables/cards/10308122086
     *
     * The reasoning that won, stated rather than smoothed. Discovery stopping at
     * its own bound is not a server fault, not an absence — `not_found` would
     * say the line is not there, which is exactly what this verdict refuses to
     * say — and not multiple matches.
     * `usage` is chosen because no HTTP RESPONSE maps to it. [fromHttpStatus] can
     * produce `auth_required`, `forbidden`, `not_found`, `rate_limit`,
     * `validation`, `limit_exceeded` and `api_error`, and never this one — so
     * `usage` cannot be confused with a constituent read's own answer, which is
     * the property that matters here. (`network` and `ambiguous` are equally
     * unreachable from a response; `usage` is the one of those three that also
     * describes a call the SDK declined to complete. And SDK code does raise
     * [Usage] elsewhere, for a bad argument or a URL it refuses — the claim is
     * about what a response can become, not about where the code appears.)
     * [reason] carries the precision either way.
     *
     * Retryability is a separate field, and the answer Python argued for is the
     * one every port now carries: [RecordingSummaryFailure] leaves
     * [BasecampException.retryable] at its `false` default, because both of
     * this verdict's reasons are deterministic for the same account state and a
     * retry loop would re-run the identical search forever.
     */
    class RecordingSummaryFailure internal constructor(
        /**
         * Typed failure token — the composite's own vocabulary, and the thing
         * to branch on. It is NOT this exception's [code]: [code] is the closed
         * SPEC §6 taxonomy, and none of these tokens is a member of it. See the
         * derivation table above.
         */
        val reason: String,
        message: String,
        hint: String? = null,
        /** The pointer's bucket, on the failures raised after routing. */
        val bucketId: Long? = null,
        /** The pointer's recording id, on the failures raised after routing. */
        val recordingId: Long? = null,
        /**
         * The bucket the read actually returned, on
         * [RECORDING_BUCKET_MISMATCH]. Both halves are carried, because the
         * whole content of that failure is that they differ and [bucketId]
         * alone cannot say which one it is.
         */
        val readBucketId: Long? = null,
        /** The Campfire candidates tried, in order; empty when none were visible. */
        val campfireIds: List<Long> = emptyList(),
        /**
         * Whether the cached discovery sources were re-read before concluding.
         * False when every source had been read within the refresh floor, so a
         * Campfire created in that window was not seen: the conclusion stands on
         * data up to that old, and a retry after the floor sees the current
         * sources.
         */
        val refreshed: Boolean = false,
        /**
         * Candidates from the cache that the refreshed sources no longer list —
         * Campfires the caller could see when the cache filled and cannot now.
         * Set only when [refreshed].
         */
        val staleCampfireIds: List<Long> = emptyList(),
    ) : BasecampException(message, recordingSummaryCode(reason), hint)

    /**
     * A move or copy that [com.basecamp.sdk.services.RecordingsService.moveAndWait]
     * or `copyAndWait` could not complete (SPEC.md Appendix F, Filing Waits).
     * [reason] says how far it got and is the thing to branch on:
     * [FILING_REFUSED] (nothing was filed; safe to try again),
     * [FILING_MAY_HAVE_STARTED] (a 5xx or dropped connection on the start, or a
     * 409 or 410 about its `Idempotency-Key`, whose earlier request may have
     * filed; look before trying again), [FILING_FAILED] or [FILING_UNSETTLED]
     * (still running when the wait ended; poll [filing]'s id).
     *
     * Only a refusal takes its cause's [code] and [retryable]. The others report
     * `api_error`, not retryable, so a 404 from a poll or a 503 on a start that
     * may have filed cannot read as a refusal to try again.
     */
    class FilingFailure internal constructor(
        val reason: String,
        message: String,
        /** The filing's last known state; null when the start never answered with one. */
        val filing: com.basecamp.sdk.generated.models.Filing? = null,
        cause: Throwable? = null,
    ) : BasecampException(
        message,
        code = (cause as? BasecampException)?.takeIf { reason == FILING_REFUSED }?.code ?: CODE_API,
        httpStatus = (cause as? BasecampException)?.takeIf { reason == FILING_REFUSED }?.httpStatus,
        retryable = (cause as? BasecampException)?.takeIf { reason == FILING_REFUSED }?.retryable ?: false,
        cause = cause,
    )

    /**
     * Hard resource-first OAuth discovery selection/validation failure
     * (SPEC.md §16). THROWN, never returned as a Launchpad fallback, so no
     * consumer can convert it into a Launchpad request. [reason] carries the
     * typed failure token (e.g. `ambiguous_issuers`, `issuer_mismatch`).
     *
     * Its [code] is `validation` for consumer/capability-shaped reasons
     * (`capability_unavailable`) and `api_error` for advertised-metadata faults,
     * mirroring the TypeScript reference.
     */
    class DiscoverySelection(
        /** Typed selection failure token; see SPEC.md §16 fallback table. */
        val reason: String,
        message: String,
        hint: String? = null,
        cause: Throwable? = null,
    ) : BasecampException(
        message,
        if (reason == "capability_unavailable") CODE_VALIDATION else CODE_API,
        hint,
        null,
        false,
        null,
        cause,
    )

    /**
     * Terminal RFC 8628 device authorization grant failure (SPEC.md §16). A
     * single [reason] carries the precise outcome; the parent [code] (and thus
     * [exitCode]) is DERIVED from it so callers can branch on either the precise
     * [reason] or the coarse [code]:
     *
     * | reason          | code            | retryable |
     * |-----------------|-----------------|-----------|
     * | `access_denied` | `auth_required` | no        |
     * | `expired`       | `auth_required` | no        |
     * | `transport`     | `network`       | yes       |
     * | `unavailable`   | `validation`    | no        |
     * | `cancelled`     | `usage`         | no        |
     *
     * Native coroutine cancellation propagates as [kotlin.coroutines.cancellation.CancellationException]
     * rather than becoming `DeviceFlow(cancelled)`; the `cancelled` reason exists
     * only for a non-native cancel signal (SPEC.md §16 terminal-outcomes table).
     */
    class DeviceFlow(
        /** Typed device-flow outcome; see the table above. */
        val reason: String,
        message: String = deviceFlowDefaultMessage(reason),
        cause: Throwable? = null,
    ) : BasecampException(
        message,
        deviceFlowCode(reason),
        null,
        null,
        reason == DEVICE_TRANSPORT,
        null,
        cause,
    )

    companion object {
        const val CODE_AUTH = "auth_required"
        const val CODE_FORBIDDEN = "forbidden"
        const val CODE_NOT_FOUND = "not_found"
        const val CODE_RATE_LIMIT = "rate_limit"
        const val CODE_NETWORK = "network"
        const val CODE_API = "api_error"
        const val CODE_VALIDATION = "validation"
        const val CODE_AMBIGUOUS = "ambiguous"
        const val CODE_USAGE = "usage"
        const val CODE_LIMIT_EXCEEDED = "limit_exceeded"
        const val CODE_CACHE_MISS = "cache_miss"

        /**
         * The [RecordingSummaryFailure] tokens. They are the composite's own
         * error identities, not HTTP statuses, and they are the vocabulary
         * `conformance/tests/recording_summary.json` draws on — it asserts two
         * of the five today (`no_recording_type` and `recording_unresolved`),
         * and those two are pinned across every SDK.
         *
         * Three strings sit in this neighbourhood and only two of them are the
         * same: a token here equals the fixture's `errorType`, and neither
         * equals the exception's [code] or a fixture's `errorCode`, which are
         * SPEC §6's closed taxonomy. [RecordingSummaryFailure] derives the one
         * from the other.
         */
        const val RECORDING_NO_TYPE = "no_recording_type"
        const val RECORDING_UNKNOWN_TYPE = "unknown_recording_type"
        const val RECORDING_UNRESOLVED = "recording_unresolved"
        const val CAMPFIRE_DISCOVERY_INCOMPLETE = "campfire_discovery_incomplete"
        const val RECORDING_BUCKET_MISMATCH = "bucket_mismatch"

        // Filing outcomes (see [FilingFailure]), in the fixture's vocabulary.
        const val FILING_REFUSED = "filing_refused"
        const val FILING_MAY_HAVE_STARTED = "filing_may_have_started"
        const val FILING_FAILED = "filing_failed"
        const val FILING_UNSETTLED = "filing_unsettled"

        // RFC 8628 device-flow reasons (see [DeviceFlow]).
        const val DEVICE_ACCESS_DENIED = "access_denied"
        const val DEVICE_EXPIRED = "expired"
        const val DEVICE_TRANSPORT = "transport"
        const val DEVICE_UNAVAILABLE = "unavailable"
        const val DEVICE_CANCELLED = "cancelled"

        /**
         * The coarse SPEC §6 code a [RecordingSummaryFailure] reports under;
         * see the derivation table on that class. The `else` is deliberate: a
         * reason added without a row here reports `usage` rather than reaching
         * [exitCodeFor]'s `else`, which yields EXIT_API — so a new verdict can
         * never announce itself with the exit code of a server fault.
         */
        private fun recordingSummaryCode(reason: String): String = when (reason) {
            RECORDING_UNRESOLVED -> CODE_NOT_FOUND
            RECORDING_NO_TYPE,
            RECORDING_UNKNOWN_TYPE,
            RECORDING_BUCKET_MISMATCH,
            CAMPFIRE_DISCOVERY_INCOMPLETE -> CODE_USAGE
            else -> CODE_USAGE
        }

        /** Derives a [DeviceFlow]'s parent error code from its reason. */
        private fun deviceFlowCode(reason: String): String = when (reason) {
            DEVICE_ACCESS_DENIED, DEVICE_EXPIRED -> CODE_AUTH
            DEVICE_TRANSPORT -> CODE_NETWORK
            DEVICE_UNAVAILABLE -> CODE_VALIDATION
            DEVICE_CANCELLED -> CODE_USAGE
            else -> CODE_API
        }

        /** Default human-readable message for a [DeviceFlow] reason. */
        private fun deviceFlowDefaultMessage(reason: String): String = when (reason) {
            DEVICE_ACCESS_DENIED -> "The authorization request was denied"
            DEVICE_EXPIRED -> "Device code expired before authorization completed"
            DEVICE_TRANSPORT -> "Device flow transport failure"
            DEVICE_UNAVAILABLE ->
                "The selected authorization server does not support the device authorization grant"
            DEVICE_CANCELLED -> "Device flow cancelled"
            else -> "Device flow failed: $reason"
        }

        private const val EXIT_OK = 0
        private const val EXIT_USAGE = 1
        private const val EXIT_NOT_FOUND = 2
        private const val EXIT_AUTH = 3
        private const val EXIT_FORBIDDEN = 4
        private const val EXIT_RATE_LIMIT = 5
        private const val EXIT_NETWORK = 6
        private const val EXIT_API = 7
        private const val EXIT_AMBIGUOUS = 8
        private const val EXIT_VALIDATION = 9
        private const val EXIT_LIMIT_EXCEEDED = 10
        private const val EXIT_CACHE_MISS = 11

        /** Maps an error code to a CLI exit code. */
        fun exitCodeFor(code: String): Int = when (code) {
            CODE_USAGE -> EXIT_USAGE
            CODE_NOT_FOUND -> EXIT_NOT_FOUND
            CODE_AUTH -> EXIT_AUTH
            CODE_FORBIDDEN -> EXIT_FORBIDDEN
            CODE_RATE_LIMIT -> EXIT_RATE_LIMIT
            CODE_NETWORK -> EXIT_NETWORK
            CODE_API -> EXIT_API
            CODE_AMBIGUOUS -> EXIT_AMBIGUOUS
            CODE_VALIDATION -> EXIT_VALIDATION
            CODE_LIMIT_EXCEEDED -> EXIT_LIMIT_EXCEEDED
            CODE_CACHE_MISS -> EXIT_CACHE_MISS
            else -> EXIT_API
        }

        /** Maximum length for error messages to prevent unbounded memory growth. */
        private const val MAX_ERROR_MESSAGE_LENGTH = 500

        /** Truncates error messages to a safe length. */
        internal fun truncateMessage(s: String): String =
            if (s.length <= MAX_ERROR_MESSAGE_LENGTH) s
            else s.take(MAX_ERROR_MESSAGE_LENGTH - 3) + "..."

        /**
         * Flattens a field-keyed errors map as "field: msg1; msg2, other: msg"
         * — fields sorted lexicographically, a field's messages joined with
         * "; ", fields joined with ", ". This shape is shared by all six SDKs;
         * change it everywhere or nowhere.
         */
        internal fun flattenFieldErrors(fieldErrors: Map<String, List<String>>): String =
            fieldErrors.keys.sorted()
                .joinToString(", ") { field -> "$field: ${fieldErrors.getValue(field).joinToString("; ")}" }

        /** Creates a [BasecampException] from an HTTP status code and response body. */
        fun fromHttpStatus(
            httpStatus: Int,
            message: String? = null,
            hint: String? = null,
            requestId: String? = null,
            retryAfterSeconds: Int? = null,
            fieldErrors: Map<String, List<String>>? = null,
            confirmationPeople: List<com.basecamp.sdk.generated.models.TemplateLibraryConfirmationPerson>? = null,
        ): BasecampException {
            val msg = truncateMessage(message ?: "Request failed (HTTP $httpStatus)")
            return when (httpStatus) {
                401 -> Auth(msg, hint, requestId)
                403 -> Forbidden(msg, hint, requestId)
                404 -> NotFound(msg, hint, requestId)
                429 -> RateLimit(retryAfterSeconds, msg, hint, requestId)
                400 -> Validation(msg, hint, httpStatus, requestId, fieldErrors)
                422 -> confirmationPeople?.takeIf { it.isNotEmpty() }?.let {
                    PeopleConfirmationRequired(msg, it, hint, requestId, fieldErrors)
                } ?: Validation(msg, hint, httpStatus, requestId, fieldErrors)
                // A 5xx status carrying a client fact: the account is out of
                // storage, or at its webhook ceiling. Matched before the else
                // arm, which would make it a retryable Api.
                507 -> LimitExceeded(msg, hint, requestId)
                else -> Api(msg, httpStatus, hint, httpStatus in 500..599, requestId, retryAfterSeconds = retryAfterSeconds)
            }
        }
    }
}
