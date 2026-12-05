package com.basecamp.sdk.oauth

import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.http.currentTimeMillis
import com.basecamp.sdk.http.defaultHttpClient
import com.basecamp.sdk.requireSecureEndpoint
import com.basecamp.sdk.redactTransportError
import io.ktor.client.HttpClient
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.timeout
import io.ktor.client.request.accept
import io.ktor.client.request.forms.FormDataContent
import io.ktor.client.request.preparePost
import io.ktor.client.request.setBody
import io.ktor.http.ContentType
import io.ktor.http.Parameters
import io.ktor.http.parametersOf
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.serialization.SerialName
import kotlinx.serialization.SerializationException
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TimeMark
import kotlin.time.TimeSource

/*
 * RFC 8628 device authorization grant (SPEC.md §16).
 *
 * Three suspend functions mirror the shipping TypeScript reference in the Kotlin
 * coroutines idiom:
 *   - [requestDeviceAuthorization] — obtain a device/user code pair.
 *   - [pollDeviceToken] — run the §3.5 polling loop against the token endpoint.
 *   - [performDeviceLogin] — orchestrate request → display → poll for an
 *     already-selected [OAuthConfig].
 *
 * Both network-facing functions are TLS-guarded via [requireSecureEndpoint]. The
 * polling clock is a monotonic [TimeSource] (default [TimeSource.Monotonic]),
 * injectable so tests lock it to virtual time. Waiting uses [delay], so `runTest`
 * drives it with virtual time and cancellation is cooperative: a
 * [CancellationException] propagates untouched rather than becoming a
 * [BasecampException.DeviceFlow].
 */

/** URN grant type for the device authorization grant (RFC 8628 §3.4). */
const val DEVICE_CODE_GRANT_TYPE = "urn:ietf:params:oauth:grant-type:device_code"

/** Default polling interval when the server omits `interval` (RFC 8628 §3.2). */
private const val DEFAULT_INTERVAL_SECONDS = 5L

/** slow_down bumps the interval by this many seconds, sustained (RFC 8628 §3.5). */
private const val SLOW_DOWN_INCREMENT_SECONDS = 5L

/** Cap on exponential backoff after connection timeouts. */
private const val MAX_BACKOFF_SECONDS = 60L

/** Bounded per-request timeout for every device-flow HTTP round-trip. */
private const val DEVICE_REQUEST_TIMEOUT_MS = 30_000L

/** Cap on a device-flow response body (1 MiB) — device/token docs are tiny. */
private const val MAX_DEVICE_BODY_BYTES = 1L * 1024 * 1024

/**
 * Ceiling for `expires_in`/`interval`: 2147483 s (~24.8 days) is the largest
 * whole-second duration whose millisecond form fits a 32-bit signed timer.
 * Shared across all five SDKs (SPEC.md) — an unbounded value such as 1e100 is
 * a malformed response, not a schedulable deadline.
 */
private const val MAX_DEVICE_SECONDS = 2_147_483L

/**
 * Ceiling for an OAuth token's `expires_in` (2147483647 s ~= 68 years):
 * cross-runtime safe and vastly beyond any realistic token lifetime. Unlike
 * [MAX_DEVICE_SECONDS] this bounds `expiresAt` arithmetic rather than a timer —
 * a large finite value (e.g. `Long.MAX_VALUE`) would overflow `it * 1000` and
 * yield a garbage deadline, so a value past this ceiling is a malformed
 * response. Shared across all five SDKs.
 */
private const val MAX_TOKEN_LIFETIME_SECONDS = 2_147_483_647L

private val deviceJson = Json { ignoreUnknownKeys = true }

/**
 * Builds an SSRF-hardened HTTP client for device-flow requests: redirects
 * suppressed ([HttpClient.followRedirects] = false, so a 3xx surfaces as a
 * non-2xx rather than the client chasing an attacker-influenced `Location`) and
 * a bounded per-request timeout (HttpTimeout) so a stalled request can never
 * blow past the polling deadline unbounded.
 *
 * When [baseClient] is supplied its engine is reused but wrapped so the hardening
 * applies regardless; the returned wrapper is always closed by the caller and,
 * because Ktor only closes engines it created, the borrowed engine survives.
 */
private fun hardenedDeviceClient(baseClient: HttpClient?): HttpClient {
    val engine = baseClient?.engine
    return if (engine != null) {
        HttpClient(engine) {
            followRedirects = false
            expectSuccess = false
            install(HttpTimeout) { requestTimeoutMillis = DEVICE_REQUEST_TIMEOUT_MS }
        }
    } else {
        defaultHttpClient {
            followRedirects = false
            expectSuccess = false
            install(HttpTimeout) { requestTimeoutMillis = DEVICE_REQUEST_TIMEOUT_MS }
        }
    }
}

/**
 * A device/user code pair from the authorization server (RFC 8628 §3.2).
 *
 * @property verificationUriComplete Optional pre-filled verification URI
 *   (`verification_uri` with the user code embedded).
 * @property expiresIn Lifetime of the codes in seconds.
 * @property interval Minimum seconds between token polls (defaults to 5).
 */
data class DeviceAuthorization(
    val deviceCode: String,
    val userCode: String,
    val verificationUri: String,
    val verificationUriComplete: String?,
    val expiresIn: Long,
    val interval: Long,
)

/**
 * Raw token response for the device path. `expires_in` decodes as [Double] (the
 * shared [RawTokenResponse] uses [Long], which throws on an integer-valued float
 * like 3600.0) so the cross-SDK contract — accept 3600.0, reject fractional —
 * can be enforced in validation rather than by decoder happenstance. `token_type`
 * stays nullable (no decoder default) so an explicit `"token_type": ""` remains
 * distinguishable from an absent field: absent defaults to Bearer, explicit empty
 * is malformed (api_error) — matching the other SDKs.
 */
@Serializable
private data class RawDeviceTokenResponse(
    @SerialName("access_token") val accessToken: String,
    @SerialName("refresh_token") val refreshToken: String? = null,
    @SerialName("token_type") val tokenType: String? = null,
    @SerialName("expires_in") val expiresIn: Double? = null,
    val scope: String? = null,
    val resource: String? = null,
)

/** Raw RFC 8628 device authorization response; all fields nullable to validate. */
@Serializable
private data class RawDeviceAuthorization(
    @SerialName("device_code") val deviceCode: String? = null,
    @SerialName("user_code") val userCode: String? = null,
    @SerialName("verification_uri") val verificationUri: String? = null,
    @SerialName("verification_uri_complete") val verificationUriComplete: String? = null,
    // Decoded as Double so an integer-valued float (900.0) parses instead of
    // throwing; whole-second enforcement + Long conversion happens in validation,
    // matching the other SDKs (which accept 900.0 but reject fractional 2.5).
    @SerialName("expires_in") val expiresIn: Double? = null,
    val interval: Double? = null,
)

/**
 * RFC 8628 durations are integer seconds. Returns the whole-second [Long] for a
 * positive integer-valued number (900 or 900.0) no greater than
 * [MAX_DEVICE_SECONDS], or null for absent, non-positive, fractional (2.5), or
 * oversized (1e100) values — the caller raises api_error on null.
 */
private fun wholeSecondsOrNull(value: Double?): Long? {
    if (value == null || value <= 0.0 || value > MAX_DEVICE_SECONDS.toDouble() || value % 1.0 != 0.0) return null
    return value.toLong()
}

/**
 * Requests a device/user code pair (RFC 8628 §3.1–3.2).
 *
 * POSTs `client_id` (and `scope` ONLY when set, so the server applies its default
 * `read`) to [deviceAuthorizationEndpoint] as `application/x-www-form-urlencoded`.
 * TLS-guarded before any socket opens.
 *
 * ```kotlin
 * val auth = requestDeviceAuthorization(config.deviceAuthorizationEndpoint!!, "basecamp-cli")
 * println("Visit ${auth.verificationUri} and enter ${auth.userCode}")
 * ```
 *
 * @throws BasecampException.Validation if [clientId] is empty.
 * @throws BasecampException.DeviceFlow (reason `transport`) on a network failure.
 * @throws BasecampException.Api on a non-2xx response or invalid/incomplete body.
 */
suspend fun requestDeviceAuthorization(
    deviceAuthorizationEndpoint: String,
    clientId: String,
    scope: String? = null,
    client: HttpClient? = null,
): DeviceAuthorization {
    requireSecureEndpoint(deviceAuthorizationEndpoint, "device authorization endpoint")
    if (clientId.isEmpty()) {
        throw BasecampException.Validation("Client ID is required for device authorization")
    }

    val params = Parameters.build {
        append("client_id", clientId)
        // Omit scope entirely when unset so the server applies its default (`read`).
        if (!scope.isNullOrEmpty()) append("scope", scope)
    }

    val httpClient = hardenedDeviceClient(client)
    try {
        return httpClient.preparePost(deviceAuthorizationEndpoint) {
            accept(ContentType.Application.Json)
            setBody(FormDataContent(params))
        }.execute { response ->
            // Re-check cancellation BEFORE classifying the completed response:
            // an engine that ignores coroutine cancellation can cancel the
            // caller and still complete a non-2xx or malformed response, and
            // the native CancellationException must win over every completed
            // outcome — matching the token poll's pre-classification re-check.
            currentCoroutineContext().ensureActive()
            val status = response.status.value
            if (status < 200 || status >= 300) {
                // Non-2xx (including a suppressed 3xx) is api_error, not transport.
                // retryable = false even for a 5xx (overriding Api's 5xx default):
                // in the device flow only the transport reason is retryable — a
                // completed API fault ends the flow, matching the other four SDKs.
                throw BasecampException.Api(
                    "Device authorization failed with status $status",
                    httpStatus = status,
                    retryable = false,
                )
            }
            val body = readBoundedText(response, MAX_DEVICE_BODY_BYTES)
            // Re-check after the body read, BEFORE decoding: an engine whose
            // body channel cancels the caller while yielding malformed JSON
            // must surface the native cancellation, not the parse Api error.
            currentCoroutineContext().ensureActive()
            val raw = try {
                deviceJson.decodeFromString<RawDeviceAuthorization>(body)
            } catch (_: SerializationException) {
                // No cause: kotlinx embeds JSON input excerpts in decoder
                // messages, and the body carries the device_code — a logged
                // exception chain must not disclose it.
                throw BasecampException.Api(
                    "Failed to parse device authorization response",
                    httpStatus = status,
                )
            }
            // A custom engine that ignores coroutine cancellation can complete
            // a valid response after the caller cancelled: re-check before
            // handing back a usable device code (Go/TS re-check ctx/signal at
            // the same seam).
            currentCoroutineContext().ensureActive()
            validateDeviceAuthorization(raw, status)
        }
    } catch (e: CancellationException) {
        // Cooperative coroutine cancellation — propagate, never wrap.
        throw e
    } catch (e: BasecampException) {
        throw e
    } catch (e: Throwable) {
        val projected = redactTransportError(e, deviceAuthorizationEndpoint, requestTimeoutMillis = DEVICE_REQUEST_TIMEOUT_MS)
        throw BasecampException.DeviceFlow(
            BasecampException.DEVICE_TRANSPORT,
            "Device authorization request failed: ${projected.message ?: projected::class.simpleName}",
            cause = projected,
        )
    } finally {
        httpClient.close()
    }
}

private fun validateDeviceAuthorization(raw: RawDeviceAuthorization, status: Int): DeviceAuthorization {
    if (raw.deviceCode.isNullOrEmpty() || raw.userCode.isNullOrEmpty() || raw.verificationUri.isNullOrEmpty()) {
        throw BasecampException.Api("Invalid device authorization response: missing required fields", httpStatus = status)
    }
    val expiresIn = wholeSecondsOrNull(raw.expiresIn)
        ?: throw BasecampException.Api(
            "Invalid device authorization response: expires_in must be a positive integer no greater than $MAX_DEVICE_SECONDS",
            httpStatus = status,
        )
    val interval = when (raw.interval) {
        null -> DEFAULT_INTERVAL_SECONDS
        else -> wholeSecondsOrNull(raw.interval)
            ?: throw BasecampException.Api(
                "Invalid device authorization response: interval must be a positive integer no greater than $MAX_DEVICE_SECONDS",
                httpStatus = status,
            )
    }
    return DeviceAuthorization(
        deviceCode = raw.deviceCode,
        userCode = raw.userCode,
        verificationUri = raw.verificationUri,
        verificationUriComplete = raw.verificationUriComplete,
        expiresIn = expiresIn,
        interval = interval,
    )
}

/**
 * Polls the token endpoint until the user approves, denies, or the codes expire
 * (RFC 8628 §3.4–3.5).
 *
 * The loop waits at least [interval] seconds between polls (via [delay]), honours
 * a sustained `slow_down` (+5s for this and every subsequent poll), enforces a
 * monotonic expiry [deadline][TimeSource] computed from [timeSource], and backs
 * off exponentially on connection timeouts — the backoff is transient, reset to
 * the server-driven interval by the next completed round-trip, so intermittent
 * timeouts never permanently inflate the cadence. Coroutine cancellation propagates as
 * a [CancellationException] — it is never converted to a
 * [BasecampException.DeviceFlow].
 *
 * @param interval Minimum seconds between polls.
 * @param expiresIn Code lifetime in seconds; anchors the default [deadline].
 * @param timeSource Monotonic clock for the deadline; tests inject virtual time.
 * @param deadline Absolute expiry deadline. Defaults to `expiresIn` from now, but
 *   [performDeviceLogin] passes a deadline anchored at code issuance so display
 *   time counts against the lifetime rather than resetting it. Must be no later
 *   than `expiresIn` from now — a deadline can only shorten the validated
 *   lifetime, never extend it.
 * @throws BasecampException.DeviceFlow reason `access_denied` on denial,
 *   `expired` on expiry, `transport` on a non-timeout network failure.
 * @throws BasecampException.Api on an unrecognized error code or a parse failure.
 * @throws BasecampException.Usage when [interval] or [expiresIn] is not a
 *   positive number of seconds within the shared device ceiling, or when
 *   [deadline] is later than `expiresIn` from now.
 */
suspend fun pollDeviceToken(
    tokenEndpoint: String,
    clientId: String,
    deviceCode: String,
    interval: Long,
    expiresIn: Long,
    timeSource: TimeSource = TimeSource.Monotonic,
    client: HttpClient? = null,
    deadline: TimeMark = timeSource.markNow() + expiresIn.seconds,
): OAuthToken {
    requireSecureEndpoint(tokenEndpoint, "token endpoint")

    // Caller-input sanity for this exported entry point (usage, not RFC response
    // validation, which performDeviceLogin's path already applies): a non-positive
    // duration builds an already-passed deadline, and an oversized one saturates
    // Duration to infinite so the deadline NEVER passes — an unbounded poll loop.
    // Mirrors the Go/TS/Python/Ruby caller guards.
    for ((name, value) in listOf("expiresIn" to expiresIn, "interval" to interval)) {
        if (value <= 0 || value > MAX_DEVICE_SECONDS) {
            throw BasecampException.Usage(
                "pollDeviceToken: $name must be a positive number of seconds no greater than $MAX_DEVICE_SECONDS",
            )
        }
    }

    // A caller-supplied deadline can only SHORTEN the validated lifetime, never
    // extend it: a mark later than expiresIn from now would keep token requests
    // running after the server-issued code expired. The issuance-anchored mark
    // performDeviceLogin passes is always at or before this bound (the clock
    // only advances after issuance). An already-passed mark stays legal — it
    // surfaces as the expired flow.
    if (-deadline.elapsedNow() > expiresIn.seconds) {
        throw BasecampException.Usage(
            "pollDeviceToken: deadline must be no later than expiresIn seconds from now",
        )
    }

    // Server-driven cadence: the initial interval plus sustained slow_down bumps.
    var intervalSeconds = interval
    // Transient timeout backoff, tracked SEPARATELY from the server-driven
    // interval so intermittent timeouts can never permanently inflate the
    // cadence: each wait is max(interval, backoff), a timeout doubles the
    // backoff (capped), and any completed round-trip resets it to the interval.
    var backoffSeconds = intervalSeconds
    // One-shot next-wait override from a 429 too_many_requests Retry-After
    // (SPEC §16): consumed by the next wait, never inflating the slow_down
    // interval. 0 = none.
    var overrideSeconds = 0L

    val params = parametersOf(
        "grant_type" to listOf(DEVICE_CODE_GRANT_TYPE),
        "device_code" to listOf(deviceCode),
        "client_id" to listOf(clientId),
    )

    val httpClient = hardenedDeviceClient(client)
    try {
        while (true) {
            // Re-check the deadline before waiting/polling (after the display hook
            // on the first pass, before every poll thereafter).
            if (deadline.hasPassedNow()) {
                throw BasecampException.DeviceFlow(BasecampException.DEVICE_EXPIRED)
            }
            // Clamp the wait to the time remaining so a long interval or an
            // exponential backoff can never overshoot the monotonic deadline.
            val remaining = -deadline.elapsedNow()
            val wait = minOf(maxOf(intervalSeconds, backoffSeconds, overrideSeconds).seconds, remaining)
            overrideSeconds = 0L // one-shot: consumed by this wait, then gone
            delay(if (wait > Duration.ZERO) wait else Duration.ZERO)

            val postRemaining = -deadline.elapsedNow()
            if (postRemaining <= Duration.ZERO) {
                throw BasecampException.DeviceFlow(BasecampException.DEVICE_EXPIRED)
            }

            // Bound the request by the REMAINING code lifetime as well as the
            // per-request timeout: near expiry, a stalled token POST must not
            // hold the flow past the monotonic deadline for the full request
            // budget.
            val pollTimeoutMillis = minOf(DEVICE_REQUEST_TIMEOUT_MS, postRemaining.inWholeMilliseconds.coerceAtLeast(1))
            val result = try {
                postDeviceTokenPoll(httpClient, tokenEndpoint, params, pollTimeoutMillis)
            } catch (e: CancellationException) {
                // Cooperative coroutine cancellation — propagate, never wrap.
                throw e
            } catch (e: BasecampException) {
                throw e
            } catch (e: Throwable) {
                if (isConnectionTimeout(e)) {
                    // Our own connection timeout → back off and keep polling.
                    backoffSeconds = minOf(backoffSeconds * 2, MAX_BACKOFF_SECONDS)
                    continue
                }
                // Any other transport failure ends the flow.
                val projected = redactTransportError(e, tokenEndpoint, requestTimeoutMillis = pollTimeoutMillis)
                throw BasecampException.DeviceFlow(
                    BasecampException.DEVICE_TRANSPORT,
                    "Device token poll failed: ${projected.message ?: projected::class.simpleName}",
                    cause = projected,
                )
            }

            // Any completed HTTP round-trip — token, authorization_pending,
            // slow_down, or another OAuth error — resets the timeout backoff to
            // the current server-driven interval.
            backoffSeconds = intervalSeconds

            // Re-check cancellation before classifying ANY completed round
            // trip: a custom engine that ignores coroutine cancellation can
            // complete a 200, a terminal 4xx (access_denied, expired_token),
            // or a malformed response after the caller cancelled — the native
            // CancellationException must win over every completed outcome
            // (Go/TS re-check ctx/signal at the same seam).
            currentCoroutineContext().ensureActive()
            when (result) {
                is PollResult.Token -> return result.token
                PollResult.Pending -> continue
                is PollResult.TooManyRequests -> {
                    // The next wait honors the validated Retry-After via a
                    // one-shot max(interval, Retry-After) override — 0 (missing/
                    // malformed) falls back to the current interval, and the
                    // override decays after one wait.
                    overrideSeconds = result.retryAfterSeconds
                    continue
                }
                PollResult.SlowDown -> {
                    intervalSeconds += SLOW_DOWN_INCREMENT_SECONDS
                    // Re-sync the backoff to the GROWN interval (the reset above used
                    // the pre-increment value) so a later timeout doubles from the new
                    // interval, not the stale one.
                    backoffSeconds = intervalSeconds
                    continue
                }
                PollResult.AccessDenied -> throw BasecampException.DeviceFlow(BasecampException.DEVICE_ACCESS_DENIED)
                PollResult.Expired -> throw BasecampException.DeviceFlow(BasecampException.DEVICE_EXPIRED)
                // retryable = false even for a 5xx (overriding Api's 5xx default):
                // only the transport reason is retryable in the device flow.
                is PollResult.Other -> throw BasecampException.Api(
                    "Device token request failed: ${result.error}",
                    httpStatus = result.status,
                    retryable = false,
                )
            }
        }
    } finally {
        httpClient.close()
    }
    // The while(true) loop only exits via `return` or `throw`, so this point is
    // unreachable and Kotlin requires no trailing return.
}

/** One token-poll outcome (RFC 8628 §3.5). */
private sealed interface PollResult {
    data class Token(val token: OAuthToken) : PollResult
    data object Pending : PollResult
    data object SlowDown : PollResult
    data object AccessDenied : PollResult
    data object Expired : PollResult

    /**
     * The exact 429 + too_many_requests pair (SPEC §16): retryable with a
     * one-shot next-wait override. [retryAfterSeconds] is the validated
     * Retry-After delta, 0 when missing/malformed (→ current interval).
     */
    data class TooManyRequests(val retryAfterSeconds: Long) : PollResult
    data class Other(val error: String, val status: Int) : PollResult
}

/**
 * Validates a Retry-After delta for the 429 poll contract (SPEC §16): a
 * positive integral number of seconds. A representable delta beyond
 * [MAX_DEVICE_SECONDS] (the shared 32-bit-ms timer bound) CLAMPS to the
 * ceiling — the wait rule clips to the remaining code lifetime, honoring the
 * throttle. Anything else — missing, an HTTP-date, fractional, non-positive,
 * or unrepresentable (toLongOrNull() overflow) — returns 0 so the caller
 * falls back to the current interval.
 */
private fun parseRetryAfterSeconds(header: String?): Long {
    // ASCII SP/HTAB only (RFC 9110 OWS) — NOT String.trim(), whose Unicode
    // whitespace (NBSP above all) would trim a malformed value into validity.
    val trimmed = header?.trim { it == ' ' || it == '\t' } ?: return 0
    // ASCII '0'..'9' only — NOT Char.isDigit(), which is Unicode-aware and
    // accepts digit-shaped non-ASCII (fullwidth "１２", Arabic-Indic "٣٠")
    // that toLongOrNull() then converts, treating a malformed HTTP
    // delta-seconds value as valid instead of falling back to the interval.
    if (trimmed.isEmpty() || !trimmed.all { it in '0'..'9' }) return 0
    // The shared 10-significant-digit bound (SPEC §16): strip leading zeros
    // first so a padded in-range delta is honored, then treat longer strings
    // as unrepresentable → interval fallback — matching TS/Python/Ruby.
    val significant = trimmed.trimStart('0').ifEmpty { "0" }
    if (significant.length > 10) return 0
    val value = significant.toLongOrNull() ?: return 0
    if (value <= 0) return 0
    // A representable delta beyond the shared device ceiling clamps rather
    // than falling back: the wait rule clamps to the remaining code lifetime
    // anyway, so an over-ceiling throttle waits out the rest of the lifetime
    // instead of resending before the server's throttle. Only unrepresentable
    // strings (toLongOrNull() overflow above) are malformed → interval fallback.
    return minOf(value, MAX_DEVICE_SECONDS)
}

private suspend fun postDeviceTokenPoll(
    client: HttpClient,
    tokenEndpoint: String,
    params: Parameters,
    perRequestTimeoutMillis: Long = DEVICE_REQUEST_TIMEOUT_MS,
): PollResult = client.preparePost(tokenEndpoint) {
    accept(ContentType.Application.Json)
    setBody(FormDataContent(params))
    // Per-request override of the installed HttpTimeout: the poll loop clamps
    // this to the remaining code lifetime near expiry.
    timeout { requestTimeoutMillis = perRequestTimeoutMillis }
}.execute { response ->
    val status = response.status.value
    // A suppressed 3xx is an api fault whose body is unused (redirects are off, so a
    // 3xx is a misdirected/attacker-influenced endpoint, never an OAuth poll state).
    // Classify it by status BEFORE reading the body: otherwise a redirect that
    // slowly streams its body could time out mid-read and be retried by the poll
    // loop until expiry, and a body that parrots {"error":"authorization_pending"}
    // must not keep the loop polling. The message names the redirect explicitly.
    if (status in 300..399) {
        // The unread body is NOT leaked by this early return: HttpStatement.execute
        // runs cleanup() in its finally, which completes the response job and
        // cancels the raw content channel, releasing the connection.
        return@execute PollResult.Other("unexpected redirect (HTTP $status)", status)
    }

    // Every remaining status outside 200 and 4xx is terminal WITHOUT its body
    // (only a 200 carries the token and only a 4xx the OAuth error code) —
    // classify it before the read, like the 3xx above, so a 201/500 that
    // stalls while streaming its body cannot time out mid-read and be retried
    // as a transient failure until the code expires. Same non-leak guarantee.
    if (status != 200 && status !in 400..499) {
        return@execute PollResult.Other("http_$status", status)
    }

    // Bounded/streaming read: an oversized device-token body aborts here rather than
    // buffering (readBoundedText throws api_error past the cap). A 4xx body IS read —
    // it carries authorization_pending/slow_down and other OAuth errors.
    val body = readBoundedText(response, MAX_DEVICE_BODY_BYTES)
    // Re-check after the body read, BEFORE decoding: an engine whose body
    // channel cancels the caller while yielding malformed JSON must surface
    // the native cancellation, not the parse Api error.
    currentCoroutineContext().ensureActive()

    // Exactly HTTP 200, not any 2xx: RFC 8628/6749 token responses are 200, and
    // SPEC §16 pins the contract. A nonstandard 201/202 carrying an access_token
    // must not prematurely complete polling — it falls through to the OAuth-error
    // path below and terminates as api_error (http_<status>).
    if (status == 200) {
        val raw = try {
            deviceJson.decodeFromString<RawDeviceTokenResponse>(body)
        } catch (_: SerializationException) {
            // Malformed 2xx token response — api_error, NOT a retryable
            // transport. No cause: kotlinx embeds JSON input excerpts in
            // decoder messages, and the body carries the access token — a
            // logged exception chain must not disclose it.
            throw BasecampException.Api("Failed to parse device token response", httpStatus = status)
        }
        if (raw.accessToken.isEmpty()) {
            // A 2xx with an EMPTY access_token is a server/api fault
            // (api_error). isEmpty, not isBlank: tokens are opaque and the
            // cross-SDK contract requires only non-emptiness — a whitespace
            // token is the server's business.
            throw BasecampException.Api("Device token response missing access_token", httpStatus = status)
        }
        // A non-numeric expires_in (string/bool) already fails deserialization
        // above as api_error. What survives is a Double: per the cross-SDK
        // contract it must be a positive WHOLE number of seconds no greater than
        // the ceiling — an explicit 0, a fractional 3600.5, or an overflowing
        // 1e400 (parses to Infinity) is malformed, while 3600.0 is accepted and
        // converted to whole seconds. The ceiling keeps `* 1000` from wrapping.
        val expiresInSeconds = raw.expiresIn?.let {
            if (it <= 0.0 || it > MAX_TOKEN_LIFETIME_SECONDS.toDouble() || it % 1.0 != 0.0) {
                throw BasecampException.Api(
                    "Device token response expires_in must be a positive whole number of seconds " +
                        "no greater than $MAX_TOKEN_LIFETIME_SECONDS",
                    httpStatus = status,
                )
            }
            it.toLong()
        }
        // token_type, when present, must be non-empty — an explicit "" is
        // malformed token metadata (api_error), while an absent field defaults
        // to Bearer. Uniform with Go/Python/Ruby/TypeScript.
        val tokenType = raw.tokenType?.also {
            if (it.isEmpty()) {
                throw BasecampException.Api(
                    "Device token response token_type must be a non-empty string",
                    httpStatus = status,
                )
            }
        } ?: "Bearer"
        // resource: absent and JSON null decode to null (unset); when present
        // it must be non-empty (SPEC §16) — an empty binding is not a binding.
        // A non-string resource fails deserialization above.
        if (raw.resource != null && raw.resource.isEmpty()) {
            throw BasecampException.Api(
                "Device token response resource must be a non-empty string when present",
                httpStatus = status,
            )
        }
        val now = currentTimeMillis()
        val expiresAt = expiresInSeconds?.let { now + it * 1000 }
        PollResult.Token(
            OAuthToken(
                accessToken = raw.accessToken,
                refreshToken = raw.refreshToken,
                tokenType = tokenType,
                expiresIn = expiresInSeconds,
                expiresAt = expiresAt,
                scope = raw.scope,
                resource = raw.resource,
            ),
        )
    } else {
        // Non-200 (a 4xx OAuth error, or a nonstandard 2xx): the OAuth error is
        // carried in the body (3xx already returned above); a body without an
        // error code falls back to http_<status> and terminates as api_error.
        // OAuth protocol error codes are recognized ONLY on a 4xx (RFC 8628
        // §3.5 error responses are 400-class): a nonstandard 2xx (201/202) or
        // a 5xx carrying a crafted authorization_pending body must not keep
        // the loop polling — only a 200 can produce a token and only a 4xx a
        // protocol state.
        val error = if (status !in 400..499) {
            "http_$status"
        } else {
            try {
                // An explicit empty "error" decodes cleanly (the field is a required
                // non-null String, so no SerializationException fires) — normalize it to
                // http_<status> here so a blank error code is never surfaced as a dangling
                // message. Matches Go/TS/Python/Ruby, which all coerce a blank error code.
                // truncateMessage at extraction (SPEC §9's 500-unit cap): the server
                // controls this string and an unrecognized value is interpolated into
                // the api_error message; real protocol codes are short.
                BasecampException.truncateMessage(
                    deviceJson.decodeFromString<OAuthErrorResponse>(body).error.ifEmpty { "http_$status" },
                )
            } catch (e: SerializationException) {
                "http_$status"
            }
        }
        when {
            // A 429 recognizes ONLY too_many_requests (the exact retryable
            // pair, SPEC §16): a throttling endpoint whose body parrots
            // authorization_pending/slow_down must not keep the loop polling
            // until code expiry — any other code on a 429 is terminal via
            // Other. Conversely too_many_requests off a 429 is terminal too.
            status == 429 && error == "too_many_requests" ->
                // Exactly one Retry-After field line: duplicates make the
                // combined field ambiguous (headers[] silently takes the
                // first) — anything else falls back to the current interval.
                PollResult.TooManyRequests(
                    parseRetryAfterSeconds(response.headers.getAll("Retry-After")?.singleOrNull()),
                )
            status == 429 -> PollResult.Other("http_$status", status)
            error == "authorization_pending" -> PollResult.Pending
            error == "slow_down" -> PollResult.SlowDown
            error == "access_denied" -> PollResult.AccessDenied
            error == "expired_token" -> PollResult.Expired
            else -> PollResult.Other(error, status)
        }
    }
}

/**
 * Runs the full device authorization grant against an ALREADY-SELECTED [config]
 * (from discovery): capability guard → request → [display] → poll (SPEC.md §16).
 *
 * The capability guard requires BOTH [OAuthConfig.deviceAuthorizationEndpoint]
 * present AND [OAuthConfig.grantTypesSupported] advertising the device_code grant;
 * otherwise it raises [BasecampException.DeviceFlow] reason `unavailable`.
 *
 * @param display Invoked once with the code pair, after it is obtained and before
 *   polling begins — surface `userCode` + `verificationUri` to the user here. The
 *   expiry deadline is anchored at code issuance (BEFORE this hook), so time spent
 *   in `display` counts against the code's lifetime rather than resetting it; a
 *   hook that consumes the whole lifetime yields `expired` without any poll.
 * @throws BasecampException.DeviceFlow reason `unavailable` when [config] cannot
 *   do device flow; `expired` when the display hook outlasts the code; other
 *   reasons on denial/expiry/transport per [pollDeviceToken].
 */
suspend fun performDeviceLogin(
    config: OAuthConfig,
    clientId: String,
    scope: String? = null,
    display: (DeviceAuthorization) -> Unit,
    timeSource: TimeSource = TimeSource.Monotonic,
    client: HttpClient? = null,
): OAuthToken {
    val endpoint = config.deviceAuthorizationEndpoint
    val supportsDeviceGrant = config.grantTypesSupported.contains(DEVICE_CODE_GRANT_TYPE)
    // An empty endpoint string is treated as absent (not device-flow-capable): it
    // must yield `unavailable` here rather than slipping through to fail later with
    // the wrong error category when the empty URL hits the TLS/socket layer.
    if (endpoint.isNullOrEmpty() || !supportsDeviceGrant) {
        throw BasecampException.DeviceFlow(BasecampException.DEVICE_UNAVAILABLE)
    }

    val auth = requestDeviceAuthorization(endpoint, clientId, scope, client)
    // Re-check cancellation before surfacing the code: coroutine cancellation
    // normally throws at the request's own suspension points, but an injected
    // engine that ignores it can complete the round-trip after the job was
    // cancelled — the display hook must never fire then. Mirrors the
    // Go/TS/Python/Ruby orchestrators' post-request re-check.
    currentCoroutineContext().ensureActive()
    // Anchor the code's lifetime at ISSUANCE — the response's arrival, per
    // SPEC §16 — before the display hook, so a slow display eats into the
    // deadline instead of resetting it. Expiry past this point is arbitrated
    // by the server (expired_token), so receipt-anchoring fails safe.
    val deadline = timeSource.markNow() + auth.expiresIn.seconds
    display(auth)
    // Cancellation raised INSIDE the display hook (a prompt closing in
    // response to cancellation) wins over expiry: a hook that both cancels
    // and consumes the lifetime must propagate the native
    // CancellationException, not DeviceFlow(expired).
    currentCoroutineContext().ensureActive()
    // If the display hook already consumed the whole lifetime, the code is dead on
    // arrival: fail fast rather than open a doomed poll.
    if (deadline.hasPassedNow()) {
        throw BasecampException.DeviceFlow(BasecampException.DEVICE_EXPIRED)
    }
    return pollDeviceToken(
        tokenEndpoint = config.tokenEndpoint,
        clientId = clientId,
        deviceCode = auth.deviceCode,
        interval = auth.interval,
        expiresIn = auth.expiresIn,
        timeSource = timeSource,
        client = client,
        deadline = deadline,
    )
}

/**
 * True when [e] (or any cause in its chain) denotes a connection timeout — a
 * signal to back off and keep polling rather than end the flow. Matched by class
 * name so it stays engine-agnostic across Ktor transports (JVM/Native), while
 * genuine [CancellationException]s are handled separately and never reach here.
 */
private fun isConnectionTimeout(e: Throwable): Boolean {
    var current: Throwable? = e
    while (current != null) {
        if (current::class.simpleName?.contains("Timeout", ignoreCase = true) == true) return true
        current = current.cause
    }
    return false
}
