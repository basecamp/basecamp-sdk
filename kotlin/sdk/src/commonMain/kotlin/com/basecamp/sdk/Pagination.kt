package com.basecamp.sdk

import io.ktor.http.fromHttpToGmtDate
import io.ktor.util.date.GMTDate

/**
 * Metadata about a paginated list response.
 */
data class ListMeta(
    /** Total number of items across all pages (from X-Total-Count header). */
    val totalCount: Long,
    /**
     * True only when the result is incomplete: items were dropped by the
     * maxItems cap, or more pages remained (a next Link) when collection
     * stopped — at maxItems or at the page safety cap. False means the
     * result is definitely complete.
     */
    val truncated: Boolean,
)

/**
 * Options for controlling pagination behavior.
 */
data class PaginationOptions(
    /**
     * Maximum number of items to return across all pages.
     * When null or 0, all pages are fetched.
     */
    val maxItems: Int? = null,
    /**
     * Selects a single page. A positive [page] returns exactly that page in
     * exactly one request: `Link: rel="next"` is not followed, and
     * [ListMeta.truncated] reports whether a further page existed. When null,
     * 0, or negative, auto-pagination walks the whole collection.
     *
     * Only meaningful for operations whose endpoint honors `?page=`; the few
     * list endpoints that return their whole collection at once never emit a
     * next link, so pinning a page there changes nothing. See SPEC section 8.
     */
    val page: Long? = null,
)

/**
 * A list of results with pagination metadata.
 *
 * Delegates to `List<T>` so it's fully compatible with all collection operations
 * (`.forEach()`, `.map()`, `.size`, indexing, etc.). Additional metadata is
 * accessible via the [meta] property.
 *
 * ```kotlin
 * val todos = account.todos.list(todolistId)
 * println("Showing ${todos.size} of ${todos.meta.totalCount} todos")
 * todos.forEach { println(it.content) }
 * ```
 */
class ListResult<T>(
    private val items: List<T>,
    /** Pagination metadata (total count, truncation status). */
    val meta: ListMeta,
) : List<T> by items {

    override fun toString(): String = "ListResult(size=$size, meta=$meta)"

    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is ListResult<*>) return false
        return items == other.items && meta == other.meta
    }

    override fun hashCode(): Int = 31 * items.hashCode() + meta.hashCode()
}

/**
 * One page of a link-paginated list, as an operation's page sibling returns it
 * (SPEC section 8, "Single-Page Reads").
 *
 * Every walking list method (`list`, `listForProject`, ...) has a sibling
 * named with `Page` appended (`listPage`, ...) that sends exactly one request
 * and returns this. To read the following page, pass [next] back to the same
 * sibling as its `continuation`:
 *
 * ```kotlin
 * val first = account.projects.listPage()
 * first.forEach { println(it.name) }
 * val saved: String? = first.next          // persist as a plain string
 * if (saved != null) {
 *     val second = account.projects.listPage(continuation = saved)
 * }
 * ```
 *
 * Iterating a page iterates its [items].
 */
data class Page<T>(
    /** This page's items, decoded exactly as the walking method decodes them. */
    val items: List<T>,
    /**
     * The continuation for the page after this one: the absolute URL of the
     * response's `Link: rel="next"` target, already checked to be on the
     * request's origin. Null on the last page.
     *
     * Treat it as opaque: persist it as a string and hand it back to the page
     * sibling of the operation that produced it. Its form may change.
     */
    val next: String?,
    /**
     * The `X-Total-Count` header as an integer, or null when the response did
     * not carry one. Unlike [ListMeta.totalCount], absence is not reported as 0.
     */
    val totalCount: Long?,
) : Iterable<T> {
    /** True when a further page exists, i.e. [next] is not null. */
    val hasNext: Boolean get() = next != null

    override fun iterator(): Iterator<T> = items.iterator()
}

/**
 * Parses an X-Total-Count header value for a [Page]: a non-negative decimal
 * integer (ASCII digits, optionally surrounded by whitespace), or null when the
 * header is absent or is anything else — a sign, a separator, a negative
 * count, or a number too large for a [Long].
 */
internal fun parsePageTotalCount(value: String?): Long? =
    value?.trim()?.takeIf { s -> s.isNotEmpty() && s.all { it in '0'..'9' } }?.toLongOrNull()

/**
 * Parses the X-Total-Count header value.
 * Returns 0 if the header is missing or invalid.
 */
internal fun parseTotalCount(headers: Map<String, List<String>>): Long {
    val value = headers["X-Total-Count"]?.firstOrNull() ?: return 0
    return value.toLongOrNull() ?: 0
}

/**
 * Returns the contents of the first non-empty `<...>` pair, or null if there is none.
 *
 * Searching for `>` from after the `<` is what makes this correct: looking for
 * both independently from index 0 means a `>` that precedes the `<` yields
 * `end < start`, and the extraction silently fails for that part. It also
 * matches the leftmost-match semantics of `<([^>]+)>`, which is what the
 * TypeScript, Ruby and Python SDKs used to spell this with.
 *
 * An empty `<>` is skipped rather than returned, because `[^>]+` requires at
 * least one character. That scan was O(1), so the loop stays linear overall.
 */
internal fun extractAngleBracketed(part: String): String? {
    var cursor = 0
    while (true) {
        val start = part.indexOf('<', cursor)
        if (start < 0) return null

        val end = part.indexOf('>', start + 1)
        if (end < 0) return null

        if (end > start + 1) return part.substring(start + 1, end)
        cursor = start + 1
    }
}

/**
 * Extracts the `rel="next"` URL from a Link header.
 * Returns null if no next link exists.
 *
 * Example: `<https://api.example.com/page?page=2>; rel="next"` → the URL
 */
internal fun parseNextLink(linkHeader: String?): String? {
    if (linkHeader.isNullOrBlank()) return null
    for (part in linkHeader.split(",")) {
        val trimmed = part.trim()
        if (trimmed.contains("""rel="next"""")) {
            extractAngleBracketed(trimmed)?.let { return it }
        }
    }
    return null
}

/**
 * Validates that two URLs share the same origin (scheme + host + port).
 * Used to prevent SSRF via poisoned Link headers.
 */
internal fun isSameOrigin(url1: String, url2: String): Boolean {
    val a = parseAbsoluteUrl(url1) ?: return false
    val b = parseAbsoluteUrl(url2) ?: return false
    // Url.port falls back to the protocol default, so an explicit default port
    // is the same origin as no port (https://h:443 ≡ https://h).
    return a.protocol.name == b.protocol.name &&
        a.host.lowercase() == b.host.lowercase() &&
        a.port == b.port
}

// parseAbsoluteUrl and isLocalhost now live in Urls.kt alongside the shared
// origin-root / secure-endpoint guards; they remain in this same package so
// isSameOrigin below calls them unqualified.

/**
 * Parses the Retry-After header value (SPEC §6, "Retry-After Parsing Algorithm").
 *
 * 1. Integer seconds, returned when > 0.
 * 2. RFC 7231 HTTP-date, reduced to `max(0, date - now())` seconds and returned
 *    when that is > 0.
 * 3. Otherwise null — the caller falls through to the backoff formula.
 *
 * Step 2 was absent until #564, making Kotlin the one SDK of six that ignored
 * the date form entirely. It is written against ktor's `fromHttpToGmtDate` and
 * `GMTDate` rather than a hand-rolled civil-date computation, and rather than a
 * new dependency: this is Kotlin Multiplatform common code, so `java.time` and
 * `SimpleDateFormat` are unavailable, and ktor is already an `api` dependency of
 * the SDK.
 *
 * That parser tries a LIST of patterns rather than one, so this accepts more
 * than IMF-fixdate (`Sun, 06 Nov 1994 08:49:37 GMT`): also a dash-separated
 * date, a missing comma, a dash-separated time, and an asctime-like form. It
 * does NOT accept either canonical obsolete form — RFC 850 wants a long weekday
 * and a two-digit year, asctime pads the day with a space, and both are refused
 * — so this is neither "IMF-fixdate only" nor "all three RFC 7231 forms". Every
 * spelling is pinned in `PaginationTest` by probe rather than by reading the
 * pattern list, whose `***` means "exactly three characters" and decides most of
 * these.
 *
 * Left as it is, deliberately. The breadth is bounded where it matters — every
 * pattern is an HTTP-date shape, so an ISO-8601 timestamp or a bare year, the
 * values that made TypeScript's `Date.parse` dangerous, still fall through to
 * backoff — and narrowing it would move Kotlin further from RFC 7231's
 * recipient requirement rather than closer. It does mean Kotlin sits with the
 * permissive SDKs (Go's `http.ParseTime`, Python's `parsedate_to_datetime`)
 * rather than the strict ones (Ruby, Swift, TypeScript); #775 carries the
 * six-SDK table.
 *
 * Returns null if the header is missing or cannot be parsed.
 */
internal fun parseRetryAfter(value: String?): Int? {
    val trimmed = value?.trim()
    return if (trimmed.isNullOrEmpty()) {
        null
    } else if (trimmed.all { it in '0'..'9' }) {
        delaySeconds(trimmed)
    } else {
        httpDateDelaySeconds(trimmed)
    }
}

/**
 * SPEC §6 `MAX_RETRY_AFTER_SECONDS`: the value a parsed Retry-After saturates
 * at, in both wire forms — `Int.MAX_VALUE` is that number, which is no
 * coincidence: the ceiling is the narrowest `retry_after` integer any SDK
 * ships, and this is one of the two.
 */
internal const val MAX_RETRY_AFTER_SECONDS: Int = Int.MAX_VALUE

/**
 * SPEC §6 `RETRY_AFTER_CEILING_SECONDS`: a Retry-After longer than this is not
 * waited out; the response comes back as its error, carrying the server's value.
 */
internal const val RETRY_AFTER_CEILING_SECONDS: Int = 60

/**
 * SPEC §6 step 1. The digits are checked by the caller rather than left to
 * `toIntOrNull`, which accepts a leading sign: RFC 9110 spells delay-seconds
 * as `1*DIGIT`, so `+5` is not a delay. A value over the ceiling saturates
 * whatever its width — `1*DIGIT` has no upper bound, so no digit string is
 * malformed for its length, and reading "wait a very long time" as "no delay"
 * hammers a peer that just asked to be left alone. Width is tested before the
 * conversion so nothing can overflow on the way to the comparison.
 */
private fun delaySeconds(digits: String): Int? {
    val significant = digits.trimStart('0')
    if (significant.length > MAX_RETRY_AFTER_SECONDS.toString().length) return MAX_RETRY_AFTER_SECONDS
    val seconds = significant.toLongOrNull() ?: return null
    return when {
        seconds <= 0 -> null
        seconds > MAX_RETRY_AFTER_SECONDS -> MAX_RETRY_AFTER_SECONDS
        else -> seconds.toInt()
    }
}

/**
 * SPEC §6 step 2. Returns null for anything that is not a future HTTP-date in
 * one of the forms ktor accepts (the set is wider than IMF-fixdate and is
 * enumerated above) — including a malformed one, since `fromHttpToGmtDate`
 * signals that by throwing, and this sits on the retry path where an escaping
 * exception would replace a backoff with a crash.
 */
private fun httpDateDelaySeconds(value: String): Int? {
    val target = try {
        value.fromHttpToGmtDate()
    } catch (e: Exception) {
        null
    }
    return target?.let {
        // Rounded up, matching Swift's `.rounded(.up)` and TypeScript's
        // `Math.ceil`: truncating a sub-second remainder toward zero would turn
        // the shortest honoured delay into "retry immediately".
        val remainingMs = it.timestamp - GMTDate().timestamp
        val secondsUntil = if (remainingMs > 0) (remainingMs + 999) / 1000 else 0L
        // Saturate rather than wrap. A date centuries out exceeds Int seconds,
        // and a bare toInt() would hand the caller a negative delay.
        secondsUntil.takeIf { s -> s > 0 }?.coerceAtMost(MAX_RETRY_AFTER_SECONDS.toLong())?.toInt()
    }
}
