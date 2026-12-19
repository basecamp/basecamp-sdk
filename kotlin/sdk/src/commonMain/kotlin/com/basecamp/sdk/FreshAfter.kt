package com.basecamp.sdk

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
 * The `Idempotency-Key` side of SPEC.md §13 "Idempotency Keys": the field's
 * form, the minted key, and whether a response confirms the key a request sent.
 */
internal object IdempotencyKeys {
    const val HEADER = "Idempotency-Key"
    const val HONORED = "Idempotency-Key-Honored"

    /** The longest caller's key the SDK sends: a 255-character string, quoted. */
    const val MAX_KEY_LENGTH = 257

    /**
     * Whether a caller's key can be sent as given: 1 to [MAX_KEY_LENGTH]
     * characters, each 0x20–0x7E. The SDK neither quotes nor unquotes it.
     */
    fun isSendable(value: String): Boolean =
        value.length in 1..MAX_KEY_LENGTH && value.all { it.code in 0x20..0x7e }

    /** A lowercase random (version 4) UUID as a structured-field string. */
    fun mint(): String = "\"${randomUuidV4().lowercase()}\""

    /**
     * Whether [response] confirms the key [sent] carried, whatever the status:
     * an exact echo of it, or `Idempotency-Key-Honored: ?1`.
     */
    fun confirms(sent: Headers, response: Headers): Boolean {
        val key = sent.getAll(HEADER)?.singleOrNull() ?: return false
        return response.getAll(HEADER)?.singleOrNull() == key || response.getAll(HONORED)?.singleOrNull() == "?1"
    }
}

/** A random (version 4) UUID, in its canonical form. */
internal expect fun randomUuidV4(): String
