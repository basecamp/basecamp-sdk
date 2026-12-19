package com.basecamp.sdk

import com.basecamp.sdk.http.currentTimeMillis
import io.ktor.http.Headers
import io.ktor.util.AttributeKey
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlin.time.TimeSource

/**
 * The per-call freshness mode (SPEC.md §13 "Read-Your-Writes Tokens"), carried
 * as a [RequestOptions] value under [Key]. It reads on a GET or HEAD only.
 *
 * ```kotlin
 * val project = account.projects.get(projectId,
 *     requestOptions = RequestOptions.with(FreshnessMode.Key, FreshnessMode.Require))
 * ```
 */
enum class FreshnessMode {
    /** The default: the client's live tokens ride on the read, and `Freshness` changes nothing about the call. */
    Automatic,

    /**
     * Tokens ride on the read, and a read whose response maps to success fails
     * with [NotConfirmedException] unless the server answered `Freshness: fresh`.
     * Every page of a walk must be fresh. Never resent. Against a server that
     * sends no tokens it always fails: opt in only where a write must be confirmed.
     */
    Require,

    /** No tokens are attached (tokens are still captured): for a background poller. */
    Omit,
    ;

    companion object {
        /** The [RequestOptions] key the SDK reads the mode from. */
        val Key: AttributeKey<FreshnessMode> = AttributeKey("com.basecamp.sdk.FreshnessMode")
    }
}

/**
 * A read made under [FreshnessMode.Require] that the server did not confirm
 * fresh (SPEC.md §13 "Read-Your-Writes Tokens"). Never retryable, and not one
 * of SPEC §6's status-mapped errors: a separate type, so an exhaustive `when`
 * over the sealed [BasecampException] still compiles.
 *
 * On it, keep the write's pending state. While a token is live a later
 * `Require` read can still confirm; once none is, nothing can.
 */
class NotConfirmedException(
    /** `stale`, `invalid` or `unknown` (no `Freshness`, or a cache-only read). */
    val freshness: String,
    /** The status of the response that was not confirmed. */
    val httpStatus: Int,
) : Exception("The read was not confirmed fresh (freshness: $freshness, HTTP $httpStatus)") {
    /** The error code other SDKs report for this failure. */
    val code: String get() = CODE

    companion object {
        const val CODE = "not_confirmed"
    }
}

/**
 * A client's read-your-writes jar (SPEC.md §13 "Read-Your-Writes Tokens"):
 * the `Fresh-After` tokens its writes earned, which ride on its next reads so
 * a replica that has not applied those writes does not answer them. One per
 * [BasecampClient], shared by its account clients; in memory only (a token
 * lives 15 s); safe to use from any thread or coroutine.
 *
 * The SDK fills and reads it itself. This handle is for traffic the SDK does
 * not send: an app's own networking, a WebView handed a token, a CLI that
 * carries one across processes.
 */
class FreshAfterJar internal constructor() {
    /** Monotonic milliseconds; replaced by tests to move time. */
    internal var now: () -> Long = monotonicMillis()

    private class Entry(val token: String, val receivedAt: Long, val index: Long)

    /** [received] counts the tokens the jar has ever received: the next entry's index. */
    private class State(val entries: List<Entry>, val received: Long)

    private val state = MutableStateFlow(State(emptyList(), 0))

    /** The live tokens, oldest first. */
    fun tokens(): List<String> {
        val at = now()
        return state.value.entries.filter { live(it, at) }.map { it.token }
    }

    /**
     * Adds [token], received elsewhere, as if it arrived now. It supersedes
     * nothing, since nothing says what it covers.
     *
     * @throws BasecampException.Usage when [token] is outside the token
     *   grammar: 1 to 512 characters of `[A-Za-z0-9._-]`.
     */
    fun absorb(token: String) {
        if (!isToken(token)) {
            throw BasecampException.Usage(
                "A Fresh-After token is 1 to $MAX_TOKEN_LENGTH characters of letters, digits, '.', '_' and '-'"
            )
        }
        add(token, supersedeBelow = null)
    }

    /** Drops every entry. */
    fun clear() {
        state.update { State(emptyList(), it.received) }
    }

    override fun toString(): String = "FreshAfterJar(${tokens().size} live)"

    /** How many tokens the jar has received: read when a request is built, handed back to [capture]. */
    internal fun received(): Long = state.value.received

    /**
     * The tokens a read carries in its `Fresh-After`: the live ones, oldest
     * first, less the oldest while the joined value would pass
     * [MAX_HEADER_BYTES]. Empty when none is live.
     */
    internal fun sendable(): List<String> {
        val live = tokens().toMutableList()
        // Tokens are ASCII, so characters are bytes.
        while (live.isNotEmpty() && live.sumOf { it.length } + SEPARATOR.length * (live.size - 1) > MAX_HEADER_BYTES) {
            live.removeAt(0)
        }
        return live
    }

    /**
     * Captures [token], from a response to a request built when the jar had
     * received [startedAt] tokens: every entry that request's server state
     * already covers (index below [startedAt]) and any equal token go, then
     * the token joins, and the oldest go while more than [MAX_TOKENS] remain.
     */
    internal fun capture(token: String, startedAt: Long) = add(token, supersedeBelow = startedAt)

    /** Drops every entry holding one of [tokens]: a read answered `Freshness: invalid` carried them. */
    internal fun drop(tokens: Collection<String>) {
        if (tokens.isEmpty()) return
        state.update { s -> State(s.entries.filter { it.token !in tokens }, s.received) }
    }

    private fun add(token: String, supersedeBelow: Long?) {
        val at = now()
        state.update { s ->
            val kept = s.entries.filter {
                live(it, at) && it.token != token && (supersedeBelow == null || it.index >= supersedeBelow)
            }
            State((kept + Entry(token, at, s.received)).takeLast(MAX_TOKENS), s.received + 1)
        }
    }

    private fun live(entry: Entry, at: Long): Boolean = at - entry.receivedAt < TTL_MILLIS

    internal companion object {
        /** SPEC Appendix A `FRESH_AFTER_TTL`. */
        const val TTL_MILLIS = 15_000L

        /** SPEC Appendix A `FRESH_AFTER_MAX_TOKENS`. */
        const val MAX_TOKENS = 4

        /** SPEC Appendix A `FRESH_AFTER_MAX_TOKEN_LENGTH`. */
        const val MAX_TOKEN_LENGTH = 512

        /** SPEC Appendix A `FRESH_AFTER_MAX_HEADER_BYTES`. */
        const val MAX_HEADER_BYTES = 2048

        const val SEPARATOR = ", "

        const val FRESH_AFTER = "Fresh-After"
        const val FRESHNESS = "Freshness"

        fun isToken(value: String): Boolean =
            value.length in 1..MAX_TOKEN_LENGTH &&
                value.all { it in 'a'..'z' || it in 'A'..'Z' || it in '0'..'9' || it == '.' || it == '_' || it == '-' }

        /** A response's `Fresh-After`, when it is exactly one value in the token grammar. */
        fun tokenOf(headers: Headers): String? = headers.getAll(FRESH_AFTER)?.singleOrNull()?.takeIf(::isToken)

        /** A response's `Freshness`, compared case-sensitively: `fresh`, `stale`, `invalid`, or null for unknown. */
        fun freshnessOf(headers: Headers): String? =
            headers.getAll(FRESHNESS)?.singleOrNull()?.takeIf { it == "fresh" || it == "stale" || it == "invalid" }

        /** The tokens a request's `Fresh-After` carried. */
        fun carried(headers: Headers): List<String> =
            headers.getAll(FRESH_AFTER).orEmpty().flatMap { it.split(",") }.map { it.trim() }.filter { it.isNotEmpty() }

        private fun monotonicMillis(): () -> Long {
            val origin = TimeSource.Monotonic.markNow()
            return { origin.elapsedNow().inWholeMilliseconds }
        }
    }
}


/**
 * A keyed create the server refused without running it, because it cannot
 * tell whether an earlier attempt under the same key happened (SPEC.md §13
 * "Idempotency Keys", "The outcome-unknown error"): a 409
 * `idempotency_outcome_unknown` or `idempotency_unreplayable`, or a 410
 * `idempotency_key_expired`. The create may or may not have happened.
 *
 * Never retryable, and not one of SPEC §6's status-mapped errors: a separate
 * type, so an exhaustive `when` over the sealed [BasecampException] still
 * compiles. Check whether the create happened, or send it again under
 * [idempotencyKey] (as the caller's `Idempotency-Key` header) while the
 * server still remembers the key.
 */
class OutcomeUnknownException(
    /** The `Idempotency-Key` the refused request sent, as it went on the wire. */
    val idempotencyKey: String,
    /** The refusal's status: 409 or 410. */
    val httpStatus: Int,
    message: String = DEFAULT_MESSAGE,
    /** Request ID from the server for debugging. */
    val requestId: String? = null,
) : Exception(message) {
    /** The error code other SDKs report for this failure. */
    val code: String get() = CODE

    /** Always false: a blind resend is what the refusal warns against. */
    val retryable: Boolean get() = false

    /** Exit code for CLI applications: 7, as every SDK's outcome-unknown error. */
    val exitCode: Int get() = EXIT_CODE

    /** What to do about it. */
    val hint: String get() = HINT

    companion object {
        const val CODE = "outcome_unknown"
        const val EXIT_CODE = 7
        internal const val DEFAULT_MESSAGE = "The create may or may not have happened"
        internal const val HINT = "Check whether it happened, or resend it under the same Idempotency-Key"
    }
}

/**
 * The `Idempotency-Key` side of SPEC.md §13 "Idempotency Keys": the field's
 * form, the minted key, the support header and the refusal codes.
 */
internal object IdempotencyKeys {
    const val HEADER = "Idempotency-Key"
    const val HONORED = "Idempotency-Key-Honored"

    /** The longest caller's key the SDK sends: a 255-character string, quoted. */
    const val MAX_KEY_LENGTH = 257

    /** Refusal codes (SPEC §13 "Refusals"), read from an error body's top-level `code`. */
    const val IN_PROGRESS = "idempotency_in_progress"
    const val OUTCOME_UNKNOWN = "idempotency_outcome_unknown"
    const val UNREPLAYABLE = "idempotency_unreplayable"
    const val KEY_EXPIRED = "idempotency_key_expired"
    const val UNSUPPORTED = "idempotency_unsupported"

    /**
     * Whether a caller's key can be sent as given: 1 to [MAX_KEY_LENGTH]
     * characters, each 0x20–0x7E. The SDK neither quotes nor unquotes it.
     */
    fun isSendable(value: String): Boolean =
        value.length in 1..MAX_KEY_LENGTH && value.all { it.code in 0x20..0x7e }

    /**
     * A lowercase version 7 UUID (RFC 9562) as a structured-field string:
     * the first 48 bits are [nowMillis], Unix milliseconds, then the
     * version, 12 random bits, the variant and 62 more random bits, all from
     * [random] (10 bytes).
     */
    fun mint(nowMillis: Long = currentTimeMillis(), random: ByteArray = secureRandomBytes(10)): String {
        require(random.size == 10) { "a UUIDv7 takes 10 random bytes" }
        val b = ByteArray(16)
        var ms = nowMillis
        for (i in 5 downTo 0) {
            b[i] = (ms and 0xff).toByte()
            ms = ms ushr 8
        }
        random.copyInto(b, 6)
        b[6] = ((b[6].toInt() and 0x0f) or 0x70).toByte()
        b[8] = ((b[8].toInt() and 0x3f) or 0x80).toByte()
        val hex = b.joinToString("") { (it.toInt() and 0xff).toString(16).padStart(2, '0') }
        return "\"${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-" +
            "${hex.substring(16, 20)}-${hex.substring(20, 32)}\""
    }

    /** Whether [headers] carry `Idempotency-Key-Honored: ?1`, the structured-field true, exactly once. */
    fun advertises(headers: Headers): Boolean = headers.getAll(HONORED)?.singleOrNull()?.trim() == "?1"

    /** The caller's `Idempotency-Key` in [headers], matched case-insensitively, or null. */
    fun callerKey(headers: Map<String, String>): String? =
        headers.entries.firstOrNull { it.key.equals(HEADER, ignoreCase = true) }?.value

    /** An error body's top-level `code` string (SPEC §6), or null when there is none. */
    fun errorCode(bodyText: String?): String? = bodyText?.let {
        runCatching {
            (kotlinx.serialization.json.Json.parseToJsonElement(it) as? kotlinx.serialization.json.JsonObject)
                ?.get("code")
                ?.let { code -> (code as? kotlinx.serialization.json.JsonPrimitive)?.takeIf { p -> p.isString }?.content }
        }.getOrNull()
    }

    /** Whether a keyed POST's [status] and body [code] are a refusal whose outcome is unknown. */
    fun isOutcomeUnknown(status: Int, code: String?): Boolean =
        (status == 409 && (code == OUTCOME_UNKNOWN || code == UNREPLAYABLE)) || (status == 410 && code == KEY_EXPIRED)
}

/**
 * What a client knows about its API origin's handling of `Idempotency-Key`
 * (SPEC §13 "Support, per origin"): unknown until a response says, then
 * honoured or not honoured, for the client's lifetime, shared by its account
 * clients, never persisted.
 */
internal class IdempotencySupport {
    enum class State { Unknown, Honoured, NotHonoured }

    private val state = MutableStateFlow(State.Unknown)

    val current: State get() = state.value
    val honoured: Boolean get() = state.value == State.Honoured
    val unknown: Boolean get() = state.value == State.Unknown

    /**
     * Reads one API-origin response: `Idempotency-Key-Honored: ?1`, at any
     * status, makes the origin honoured; a 2xx without it makes it not
     * honoured. Nothing else changes it. A [revalidated] 2xx is a 304 a
     * store answered with its old response's headers, and withdraws nothing.
     */
    fun observe(status: Int, headers: Headers, revalidated: Boolean) {
        when {
            IdempotencyKeys.advertises(headers) -> state.value = State.Honoured
            status in 200..299 && !revalidated -> state.value = State.NotHonoured
        }
    }
}

/**
 * One call of a POST operation that is not idempotent (SPEC §13): the key it
 * sends, whether the SDK minted it, and what the call has done that it may do
 * only once. One per call, outside the retry loop, so every attempt carries
 * the same key.
 */
internal class KeyedCall(
    /** The key the SDK minted and sets, or null when the caller passed their own. */
    val mintedKey: String?,
    /** The caller's own key, sent through their request options, or null. */
    val callerKey: String?,
) {
    /** Whether the call has sent its probe (at most one per call). */
    var probed: Boolean = false

    /** Whether the call has sent its one request without the key, after a 400 `idempotency_unsupported`: never retried. */
    var resent: Boolean = false

    /** The key the call's requests carry, until a resend drops it. */
    val sentKey: String? get() = if (resent) null else mintedKey ?: callerKey
}

/** Cryptographically strong random bytes. */
internal expect fun secureRandomBytes(size: Int): ByteArray

/**
 * Whether [error], a transport failure, happened before the request could be
 * sent: no connection was made (a lookup that failed, a connection refused
 * or not made in time). Anything else may have reached the server.
 */
internal expect fun isConnectFailure(error: Throwable): Boolean
