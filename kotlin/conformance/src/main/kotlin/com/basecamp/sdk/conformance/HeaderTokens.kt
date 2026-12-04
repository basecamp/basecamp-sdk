package com.basecamp.sdk.conformance

import io.ktor.http.toHttpDate
import io.ktor.util.date.GMTDate

private val HEADER_TOKEN = Regex("""^\{\{(.*)\}\}$""")
private const val FOREIGN_ORIGIN_TOKEN = "{{foreignOrigin}}"
private val HTTPDATE_TOKEN = Regex("""^httpdate\+(\d{1,9})s$""")
private val ANY_TOKEN = Regex("""\{\{\S*""")

/**
 * Substitutes the tokens a fixture header value may carry, `{{httpdate+Ns}}`
 * (SPEC §19, conformance/schema.json), at the moment the response is served.
 * Every other value passes through untouched.
 *
 * The token resolves to the IMF-fixdate of floor(now) + N + 1 seconds: the
 * first whole second strictly more than N seconds after the second the response
 * is served in. A compliant SPEC §6 parser sees a remainder in (N − latency,
 * N + 1] and, rounding up, computes at least N whole seconds, so the fixture
 * pairs it with a `delayBetweenRequests` floor of N × 1000 ms. It exists
 * because a static fixture has no clock: a literal past date pins only the
 * fall-through, and a far-future one is differently behaved per host.
 *
 * N is one to nine digits, so the arithmetic is exact everywhere and every
 * runner's date formatter stays in range; a longer N is an unrecognised token.
 *
 * `{{foreignOrigin}}` may sit anywhere in a value (inside a Link target, or a
 * Location) and is replaced by the runner's second mock origin before anything
 * else, so a fixture can name a cross-origin URL without naming a port. Any
 * other `{{`, closed or not, left anywhere in the value throws too, not only a whole one: a
 * typo'd `<{{foreignOrign}}/projects.json?page=3>` served literally resolves as
 * a same-origin path, and a case counting foreign requests then passes having
 * never named the foreign origin.
 *
 * An unrecognised `{{…}}` throws rather than passing through: a typo'd token
 * served verbatim would be an unparseable header, which the SDK answers with
 * its ordinary backoff — the exact outcome the case exists to distinguish from.
 */
fun resolveHeaderValue(raw: String, nowMs: Long, foreignOrigin: String): String {
    val value = raw.replace(FOREIGN_ORIGIN_TOKEN, foreignOrigin)
    val token = HEADER_TOKEN.matchEntire(value)
    if (token == null) {
        ANY_TOKEN.find(value)?.let { stray ->
            throw IllegalArgumentException(
                "unrecognised header token \"${stray.value}\" in \"$value\": only a whole-value {{httpdate+Ns}} and {{foreignOrigin}} anywhere are defined (conformance/schema.json)",
            )
        }
        return value
    }
    val inner = HTTPDATE_TOKEN.matchEntire(token.groupValues[1])
        ?: throw IllegalArgumentException(
            "unrecognised header token \"$value\": only {{httpdate+Ns}} and {{foreignOrigin}} are defined (conformance/schema.json)",
        )
    val seconds = Math.floorDiv(nowMs, 1000L) + inner.groupValues[1].toLong() + 1
    return GMTDate(seconds * 1000).toHttpDate()
}

/**
 * The first header, across a case's mock responses in order, whose value does
 * not resolve, as `mockResponses[i].headers.<name>: <why>`; null when all do.
 *
 * A runner checks this before dispatch: a resolver error raised while serving
 * would reach the SDK as a transport error, and an errorRaised case would count
 * it as the error it expects.
 */
fun unresolvedHeaderToken(responseHeaders: List<Map<String, String>>): String? {
    responseHeaders.forEachIndexed { i, headers ->
        for ((name, value) in headers) {
            try {
                resolveHeaderValue(value, 0L, "http://127.0.0.1:1")
            } catch (e: IllegalArgumentException) {
                return "mockResponses[$i].headers.$name: ${e.message}"
            }
        }
    }
    return null
}
